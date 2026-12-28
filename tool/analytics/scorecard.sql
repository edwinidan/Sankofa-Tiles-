-- Full-history report only. Sandbox tables expire after 60 days.
-- Use sandbox_month.sql for the monthly archive. Never infer a full quarter from expired data.
-- Use complete daily exports. Set first_day to the first full month of schema 2.
DECLARE first_day DATE DEFAULT DATE '2027-01-01';
DECLARE cutoff DATE DEFAULT DATE_SUB(CURRENT_DATE('Africa/Accra'), INTERVAL 4 DAY);

CREATE TEMP TABLE activity AS
WITH raw AS (
  SELECT PARSE_DATE('%Y%m%d', event_date) AS day, event_timestamp AS ts,
    CONCAT(stream_id, '/', user_pseudo_id) AS player, event_name AS action,
    platform, app_info.version AS version, geo.country AS country,
    traffic_source.source AS source,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='ga_session_id') AS sid,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='install_cohort') AS install_cohort,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='age_band') AS age_band,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='traffic_type_app') AS traffic,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='attempt_id') AS attempt,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='level_id') AS level_id,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='seconds_elapsed') AS seconds_played,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='elapsed_ms') AS elapsed_ms,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='amount') AS amount,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='placement') AS placement,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='ad_format') AS ad_format,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='currency') AS currency,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='value_micros') AS micros
  FROM `adinkra-tiles.analytics_540496007.events_*`
  WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d',first_day) AND FORMAT_DATE('%Y%m%d',cutoff)
    AND user_pseudo_id IS NOT NULL
)
SELECT *, action IN ('level_started','level_resumed','first_match','level_completed',
  'level_failed','hint_used','shuffle_used','undo_used','pause_ended') AS played
FROM raw
WHERE traffic='production' OR action='first_open';

-- Keep automatic first opens only when the same session has production telemetry.
-- Users who leave before the first custom event are outside this cohort.
CREATE TEMP TABLE periods AS
SELECT a.*, grain, IF(grain='month', DATE_TRUNC(day,MONTH), DATE_TRUNC(day,QUARTER)) AS period_start
FROM activity a CROSS JOIN UNNEST(['month','quarter']) AS grain
WHERE traffic='production';

SELECT grain, period_start,
  COUNT(DISTINCT IF(played,player,NULL)) AS gameplay_users,
  COUNT(DISTINCT IF(action='level_started',attempt,NULL)) AS starts,
  COUNT(DISTINCT IF(action='level_completed',player,NULL)) AS winners,
  COUNTIF(action='level_completed') AS wins, COUNTIF(action='level_failed') AS losses,
  COUNTIF(action='board_load_failed') AS load_errors,
  APPROX_QUANTILES(IF(action='board_ready',elapsed_ms,NULL),100)[SAFE_OFFSET(95)] AS p95_ready_ms,
  COUNTIF(action='daily_reward_claimed') AS daily_claims,
  SUM(IF(action='wallet_changed' AND amount>0,amount,0)) AS cowries_in,
  SUM(IF(action='wallet_changed' AND amount<0,-amount,0)) AS cowries_out
FROM periods GROUP BY grain,period_start ORDER BY grain,period_start;

-- First session milestones and exact-day gameplay retention by install cohort.
WITH installs AS (
  SELECT a.player,a.day,a.sid,a.ts,a.source,a.platform,a.country,a.version
  FROM activity a JOIN (SELECT DISTINCT player,sid FROM activity WHERE traffic='production') b
  USING(player,sid)
  WHERE action='first_open'
  QUALIFY ROW_NUMBER() OVER(PARTITION BY player ORDER BY ts)=1
), players AS (
  SELECT i.player,i.day,i.platform,i.source,i.country,i.version,
    LOGICAL_OR(a.sid=i.sid AND a.action='board_ready') AS ready,
    LOGICAL_OR(a.sid=i.sid AND a.action='first_match') AS matched,
    LOGICAL_OR(a.sid=i.sid AND a.action='level_completed') AS won,
    ARRAY_AGG(DISTINCT IF(a.played,DATE_DIFF(a.day,i.day,DAY),-1)) AS days
  FROM installs i JOIN activity a ON a.player=i.player AND a.traffic='production' AND a.day>=i.day
  GROUP BY i.player,i.day,i.platform,i.source,i.country,i.version
)
SELECT grain, IF(grain='month',DATE_TRUNC(day,MONTH),DATE_TRUNC(day,QUARTER)) AS cohort,
  horizon, COUNT(*) AS measured_installs, COUNTIF(ready) AS ready_users,
  COUNTIF(matched) AS first_pair_users, COUNTIF(won) AS first_session_winners,
  COUNTIF(DATE_DIFF(cutoff,day,DAY)>=horizon) AS eligible,
  COUNTIF(horizon IN UNNEST(days)) AS returned,
  SAFE_DIVIDE(COUNTIF(horizon IN UNNEST(days)),COUNTIF(DATE_DIFF(cutoff,day,DAY)>=horizon)) AS retention
FROM players CROSS JOIN UNNEST(['month','quarter']) AS grain
CROSS JOIN UNNEST([1,3,7,14,30,60,90]) AS horizon
GROUP BY grain,cohort,horizon ORDER BY grain,cohort,horizon;

-- Link across periods. Count only starts with a complete seven-day follow-up.
WITH outcomes AS (
  SELECT player,attempt,ts,action,seconds_played FROM activity
  WHERE action IN ('level_completed','level_failed','level_abandoned')
  QUALIFY ROW_NUMBER() OVER(PARTITION BY player,attempt ORDER BY ts)=1
)
SELECT p.grain,p.period_start,p.level_id,COUNT(*) AS attempts,COUNT(DISTINCT p.player) AS starters,
  COUNTIF(o.action='level_completed') AS wins,COUNTIF(o.action='level_failed') AS losses,
  COUNTIF(o.action='level_abandoned') AS discarded,COUNTIF(o.action IS NULL) AS unresolved,
  APPROX_QUANTILES(IF(o.action='level_completed',o.seconds_played,NULL),2)[SAFE_OFFSET(1)] AS median_win_seconds
FROM periods p LEFT JOIN outcomes o ON p.player=o.player AND p.attempt=o.attempt
  AND o.ts BETWEEN p.ts AND p.ts+604800000000
WHERE p.action='level_started' AND DATE_DIFF(cutoff,p.day,DAY)>=7
GROUP BY p.grain,p.period_start,p.level_id ORDER BY p.grain,p.period_start,p.level_id;

SELECT grain,period_start,platform,placement,
  COUNTIF(action='reward_offer_shown') AS offers,COUNTIF(action='rewarded_ad_requested') AS requests,
  COUNTIF(action='ad_displayed') AS impressions,COUNTIF(action='reward_earned') AS earned,
  COUNTIF(action='reward_granted') AS granted,COUNTIF(action='rewarded_ad_failed') AS failed
FROM periods WHERE placement IS NOT NULL
GROUP BY grain,period_start,platform,placement ORDER BY grain,period_start,platform,placement;

-- Estimated paid callbacks only. Never add automatic ad_impression revenue to this total.
SELECT grain,period_start,platform,ad_format,placement,currency,COUNT(*) AS paid_callbacks,
  SUM(micros)/1000000 AS estimated_value
FROM periods WHERE action='ad_paid_value'
GROUP BY grain,period_start,platform,ad_format,placement,currency ORDER BY grain,period_start;

-- Initial survey event counts, separate from changes in Settings.
SELECT grain, period_start, install_cohort,
  COUNTIF(action='demographic_prompt_shown') AS age_prompts,
  COUNTIF(action='demographic_prompt_shown' AND install_cohort='new') AS age_prompts_new,
  COUNTIF(action='demographic_prompt_shown' AND install_cohort='existing') AS age_prompts_existing,
  COUNTIF(action='demographic_prompt_dismissed') AS age_dismissals,
  COUNTIF(action='demographic_declined') AS age_declines,
  COUNTIF(action='demographic_age_selected') AS age_responses,
  COUNTIF(action='demographic_age_updated') AS age_settings_changes,
  COUNTIF(action='demographic_age_selected' AND age_band='age18to24') AS age_18to24,
  COUNTIF(action='demographic_age_selected' AND age_band='age25to34') AS age_25to34,
  COUNTIF(action='demographic_age_selected' AND age_band='age35to44') AS age_35to44,
  COUNTIF(action='demographic_age_selected' AND age_band='age45to54') AS age_45to54,
  COUNTIF(action='demographic_age_selected' AND age_band='age55plus') AS age_55plus
FROM periods
WHERE STARTS_WITH(action, 'demographic_')
GROUP BY grain, period_start, install_cohort
ORDER BY grain, period_start, install_cohort;
