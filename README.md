# FAERS Data Analysis

Making publicly available adverse event reports easier to explore and understand.

## Project Overview

This project analyzes the FDA’s publicly available FAERS data to present reports of adverse events associated with medications in an accessible, understandable, and transparent way.

It aims to help anyone interested in the topic explore reporting patterns through clear visualizations and documented analytical methods.

## Objectives

- Clean and organize raw FAERS data for analysis.
- Explore reporting trends over time.
- Examine demographic characteristics and reported outcomes.
- Analyze reported drug–event combinations.
- Present findings through an interactive dashboard.
- Document data sources, processing decisions, and limitations.

## Dataset

The project uses quarterly data files from the FDA Adverse Event Reporting System (FAERS).

The dataset includes seven related tables:

| Table | Description                                |
| ----- | ------------------------------------------ |
| DEMO  | Demographic and administrative information |
| DRUG  | Reported medications and their roles       |
| REAC  | Reported adverse events                    |
| OUTC  | Reported patient outcomes                  |
| RPSR  | Report sources                             |
| THER  | Therapy dates and duration                 |
| INDI  | Indications for medication use             |

Deleted case lists (DELE) are also considered during data preparation.

## Planned Workflow

1. Download and organize quarterly data files.
2. Examine data quality, missing values, and table relationships.
3. Resolve case versions and exclude deleted cases.
4. Standardize relevant fields and create analytical features.
5. Perform exploratory data analysis.
6. Build an interactive dashboard with clear metric definitions.
7. Automate data updates and reporting where appropriate.

## Key Analysis Questions

- How do adverse event report counts change over time?
- How are reports distributed across age groups and sex?
- Which adverse events are most frequently reported with selected medications?
- Which outcomes are recorded in these reports?
- Which medications are commonly reported together?

## dbt Pipeline

Transformations live in [`dbt/`](dbt/) (dbt-bigquery).

1. Run steps 1–2 of `faers_bigquery.sql` once to create the `faers` dataset and the `ext_lines` external table.
2. Authenticate and set the project:

   ```bash
   pip install dbt-bigquery
   gcloud auth application-default login
   export FAERS_GCP_PROJECT=<your-gcp-project-id>
   ```

3. From the `dbt/` folder: `dbt build` (runs models and tests).

| Layer | Models | Purpose |
| ----- | ------ | ------- |
| staging | `stg_demo`, `stg_drug`, `stg_reac`, `stg_outc`, `stg_rpsr`, `stg_ther`, `stg_indi`, `stg_deleted_cases` | Parse raw files, cast types |
| intermediate | `int_cases` | Latest version per case, deleted cases removed |
| marts | `reports_by_quarter` | Report counts per quarter |

## Interpretation and Limitations

FAERS contains reports of suspected adverse events.

- A report does not establish that a medication caused an event.
- Report counts cannot be used to calculate the incidence of adverse events.
- Reporting patterns may be affected by missing information, duplicate reports, and reporting bias.
- Report counts alone should not be used to rank medications by safety.

Findings describe patterns within submitted reports and should be interpreted within these limitations.

## Transparency and Reproducibility

The project will document:

- Data periods and source files used.
- Data cleaning and case-selection rules.
- Definitions and denominators of reported metrics.
- Known data quality issues and analytical limitations.
- Steps required to reproduce the analysis.

## Project Status

In development. The planned workflow and deliverables will be updated as the project progresses.

## Data Source

U.S. Food and Drug Administration (FDA):
[FAERS Quarterly Data Files](https://www.fda.gov/drugs/fdas-adverse-event-reporting-system-faers/fda-adverse-event-reporting-system-faers-latest-quarterly-data-files)
