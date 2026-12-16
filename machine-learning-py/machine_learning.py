# FAERS · "Can we predict which reports turn serious?"
# Run in Google Colab (or locally with gcloud auth). Each block can be one notebook cell.
# Input: the dbt feature table ml_FAERS__serious_features (one row per report, label is_serious).

# %% 0. Setup ---------------------------------------------------------------
PROJECT = "faers-adverse-effect-atlas"
DATASET = "dbt_ooralbay_ml"                 # your dev schema for ML outputs (EU)
FEATURES = f"{PROJECT}.{DATASET}.ml_FAERS__serious_features"
SAMPLE_MOD = 20                             # 1 in 20 reports (~5%) keeps memory and cost low

CAT_COLS = ["age_group", "sex", "reporter_type", "region", "main_route", "indication_category"]
NUM_COLS = ["drug_count"]
LABEL = "is_serious"

import pandas as pd
import numpy as np
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import OneHotEncoder
from sklearn.pipeline import Pipeline
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.inspection import permutation_importance
from sklearn.metrics import roc_auc_score, precision_score, recall_score, f1_score, confusion_matrix


def load_from_bigquery():
    try:                                    # Colab: sign in with your Google account
        from google.colab import auth
        auth.authenticate_user()
    except ImportError:
        pass
    from google.cloud import bigquery
    client = bigquery.Client(project=PROJECT, location="EU")
    sql = f"""
      SELECT * FROM `{FEATURES}`
      WHERE MOD(ABS(FARM_FINGERPRINT(CAST(primary_id AS STRING))), {SAMPLE_MOD}) = 0
    """
    return client, client.query(sql).to_dataframe()


# %% 1. Model -----------------------------------------------------------------
def make_pipeline(kind="gbm"):
    pre = ColumnTransformer([
        ("cat", OneHotEncoder(handle_unknown="infrequent_if_exist", min_frequency=200, sparse_output=False), CAT_COLS),
        ("num", "passthrough", NUM_COLS),
    ])
    if kind == "logreg":
        model = LogisticRegression(max_iter=1000, class_weight="balanced")
    else:
        model = HistGradientBoostingClassifier(max_iter=300, learning_rate=0.08, class_weight="balanced", random_state=42)
    return Pipeline([("prep", pre), ("model", model)])


def run(df):
    df = df.copy()
    for c in CAT_COLS: df[c] = df[c].fillna("Unknown").astype(str)
    df["drug_count"] = df["drug_count"].fillna(0).clip(upper=30)
    train, test = df[~df["is_eval"].astype(bool)], df[df["is_eval"].astype(bool)]   # 2018–2023 vs 2024–2025
    X_tr, y_tr = train[CAT_COLS + NUM_COLS], train[LABEL].astype(int)
    X_te, y_te = test[CAT_COLS + NUM_COLS], test[LABEL].astype(int)

    results, models = [], {}
    for kind in ["logreg", "gbm"]:
        pipe = make_pipeline(kind).fit(X_tr, y_tr)
        p = pipe.predict_proba(X_te)[:, 1]
        yhat = (p >= 0.5).astype(int)
        results.append({"model": kind, "roc_auc": roc_auc_score(y_te, p),
                        "precision": precision_score(y_te, yhat), "recall": recall_score(y_te, yhat),
                        "f1": f1_score(y_te, yhat), "n_train": len(train), "n_test": len(test),
                        "serious_share_test": y_te.mean()})
        models[kind] = (pipe, p, yhat)
    metrics = pd.DataFrame(results)

    best = metrics.sort_values("roc_auc").iloc[-1]["model"]
    pipe, p, yhat = models[best]

    # feature importance: how much AUC drops when one column is shuffled
    idx = np.random.RandomState(0).choice(len(X_te), size=min(50_000, len(X_te)), replace=False)
    imp = permutation_importance(pipe, X_te.iloc[idx], y_te.iloc[idx], scoring="roc_auc", n_repeats=5, random_state=0)
    importance = (pd.DataFrame({"feature": CAT_COLS + NUM_COLS, "auc_drop": imp.importances_mean, "std": imp.importances_std})
                  .sort_values("auc_drop", ascending=False))

    tn, fp, fn, tp = confusion_matrix(y_te, yhat).ravel()
    confusion = pd.DataFrame({"actual": ["Not serious", "Not serious", "Serious", "Serious"],
                              "predicted": ["Not serious", "Serious", "Not serious", "Serious"],
                              "cases": [tn, fp, fn, tp]})

    seg = test.assign(predicted_risk=p)
    risk = (seg.groupby(["age_group", "indication_category"])
               .agg(cases=(LABEL, "size"), observed_serious=(LABEL, "mean"), predicted_risk=("predicted_risk", "mean"))
               .reset_index().query("cases >= 200"))
    metrics["best"] = metrics["model"] == best
    return {"ml_metrics": metrics, "ml_feature_importance": importance, "ml_confusion": confusion, "ml_segment_risk": risk}


# %% 2. Write results back for Tableau ----------------------------------------
def save(client, tables):
    from google.cloud import bigquery
    cfg = bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
    for name, frame in tables.items():
        client.load_table_from_dataframe(frame, f"{faers-adverse-effect-atlas}.{DATASET}.{name}", job_config=cfg).result()
        print("saved", name, len(frame), "rows")


if __name__ == "__main__":
    client, df = load_from_bigquery()
    print("df", df.head())
    print(df.shape, "serious share:", round(df[LABEL].mean(), 3))
    unknown = {c: round((df[c].astype(str).isin(["Unknown", "UNK"])).mean(), 3) for c in CAT_COLS}
    print("share Unknown per column:", unknown)   # >0.9 → consider dropping that column from CAT_COLS
    out = run(df)
    for k, v in out.items():
        print("\n==", k); print(v.head(12).to_string(index=False))
    save(client, out)