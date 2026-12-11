{{ config(materialized='view') }}

with demo as (

    select distinct
        case_id,
        primary_id,
        quarter,
        safe_cast(case_version as int64) as case_version

    from {{ ref('int_FAERS__demo') }}

),

reports as (

    select
        d.*,

        coalesce(
            o.outcome_combination,
            'NO DOCUMENTED OUTCOME'
        ) as outcome_combination,

        coalesce(o.outcome_count, 0)
            as outcome_count,

        case
            when o.outcome_combination is null
                then array<string>[]

            else split(o.outcome_combination, ' + ')

        end as outcome_set,

        coalesce(o.has_death, false)
            as has_death,

        coalesce(o.has_life_threatening, false)
            as has_lt

    from demo d

    left join {{ ref('int_report_outcome_features') }} o
        using (primary_id)

),

case_history as (

    select
        case_id,

        count(distinct primary_id)
            as report_count,

        array_agg(

            struct(
                primary_id,
                outcome_count,
                outcome_combination,
                outcome_set,
                has_death,
                has_lt
            )

            order by
                case_version asc,
                quarter asc,
                safe_cast(primary_id as int64) asc

            limit 1

        )[offset(0)] as first_report,

        array_agg(

            struct(
                primary_id,
                outcome_count,
                outcome_combination,
                outcome_set,
                has_death,
                has_lt
            )

            order by
                case_version desc,
                quarter desc,
                safe_cast(primary_id as int64) desc

            limit 1

        )[offset(0)] as latest_report

    from reports

    group by case_id

),

historical_outcomes as (

    select
        case_id,

        count(distinct outcome_code)
            as historical_outcome_count

    from reports

    left join unnest(outcome_set) as outcome_code
        on true

    group by case_id

),

changes as (

    select
        h.case_id,
        h.report_count,

        first_report.outcome_count
            as first_outcome_count,

        latest_report.outcome_count
            as latest_outcome_count,

        first_report.outcome_combination
            as first_outcome_combination,

        latest_report.outcome_combination
            as latest_outcome_combination,

        first_report.has_lt as first_has_lt,
        first_report.has_death as first_has_death,

        latest_report.has_lt as latest_has_lt,
        latest_report.has_death as latest_has_death,

        o.historical_outcome_count,

        array(

            select outcome
            from unnest(latest_report.outcome_set) as outcome

            except distinct

            select outcome
            from unnest(first_report.outcome_set) as outcome

        ) as added_outcomes,

        array(

            select outcome
            from unnest(first_report.outcome_set) as outcome

            except distinct

            select outcome
            from unnest(latest_report.outcome_set) as outcome

        ) as removed_outcomes

    from case_history h

    left join historical_outcomes o
        using (case_id)

),

features as (

    select
        *,

        array_length(added_outcomes)
            as added_outcome_count,

        array_length(removed_outcomes)
            as removed_outcome_count

    from changes

)

select
    *,

    case
        when report_count < 2 then null

        else added_outcome_count > 0
            or removed_outcome_count > 0

    end as has_outcome_profile_changed,

    case
        when report_count < 2
            then 'No follow-up'

        when added_outcome_count = 0
            and removed_outcome_count = 0
            then 'Unchanged'

        when first_outcome_count = 0
            and latest_outcome_count > 0
            then 'Newly documented'

        when first_outcome_count > 0
            and latest_outcome_count = 0
            then 'No longer documented'

        when added_outcome_count > 0
            and removed_outcome_count = 0
            then 'Added only'

        when added_outcome_count = 0
            and removed_outcome_count > 0
            then 'Removed only'

        else 'Added and removed'

    end as outcome_change_type,

    case
        when report_count >= 2
            and first_has_lt
            and not first_has_death

        then latest_has_death

        else null

    end as lt_to_de_transition

from features