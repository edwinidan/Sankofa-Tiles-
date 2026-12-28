-- Run on the 12th for the previous calendar month. One result set, no writes.
WITH events AS (
  SELECT PARSE_DATE('%Y%m%d',event_date) AS dt, event_name AS action,
    CONCAT(stream_id,'/',user_pseudo_id) AS player, platform,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='install_cohort') AS install_cohort,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='age_band') AS age_band,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='traffic_type_app') AS traffic,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='amount') AS amount,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='currency') AS currency,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key='value_micros') AS micros
  FROM `adinkra-tiles.analytics_540496007.events_*`
  WHERE _TABLE_SUFFIX BETWEEN
    FORMAT_DATE('%Y%m%d', DATE_SUB(DATE_TRUNC(CURRENT_DATE('Africa/Accra'),MONTH), INTERVAL 1 MONTH))
    AND FORMAT_DATE('%Y%m%d', DATE_SUB(DATE_TRUNC(CURRENT_DATE('Africa/Accra'),MONTH), INTERVAL 1 DAY))
)
SELECT DATE_TRUNC(dt,MONTH) AS report_month, COALESCE(platform,'ALL') AS platform_scope,
  COUNT(DISTINCT dt) AS days_with_events, MIN(dt) AS first_data_day, MAX(dt) AS last_data_day,
  COUNTIF(traffic='production' AND action='demographic_prompt_shown') AS age_prompts,
  COUNTIF(traffic='production' AND action='demographic_prompt_shown' AND install_cohort='new') AS age_prompts_new,
  COUNTIF(traffic='production' AND action='demographic_prompt_shown' AND install_cohort='existing') AS age_prompts_existing,
  COUNTIF(traffic='production' AND action='demographic_prompt_dismissed') AS age_dismissals,
  COUNTIF(traffic='production' AND action='demographic_declined') AS age_declines,
  COUNTIF(traffic='production' AND action='demographic_age_selected') AS age_responses,
  COUNTIF(traffic='production' AND action='demographic_age_updated') AS age_settings_changes,
  COUNTIF(traffic='production' AND action='demographic_age_selected' AND age_band='age18to24') AS age_18to24,
  COUNTIF(traffic='production' AND action='demographic_age_selected' AND age_band='age25to34') AS age_25to34,
  COUNTIF(traffic='production' AND action='demographic_age_selected' AND age_band='age35to44') AS age_35to44,
  COUNTIF(traffic='production' AND action='demographic_age_selected' AND age_band='age45to54') AS age_45to54,
  COUNTIF(traffic='production' AND action='demographic_age_selected' AND age_band='age55plus') AS age_55plus,
  COUNTIF(action='first_open') AS all_first_opens,
  COUNTIF(traffic='production') AS production_events,
  COUNT(DISTINCT IF(traffic='production' AND action IN ('level_started','level_resumed',
    'level_completed','level_failed','first_match','pause_ended','hint_used','shuffle_used','undo_used'),player,NULL)) AS gameplay_users,
  COUNTIF(traffic='production' AND action='level_started') AS starts,
  COUNTIF(traffic='production' AND action='first_match') AS first_pairs,
  COUNTIF(traffic='production' AND action='level_completed') AS wins,
  COUNTIF(traffic='production' AND action='level_failed') AS tray_losses,
  COUNTIF(traffic='production' AND action='level_abandoned') AS discarded,
  COUNTIF(traffic='production' AND action='board_load_failed') AS load_errors,
  COUNTIF(traffic='production' AND action='reward_granted') AS ad_grants,
  COUNTIF(traffic='production' AND action='ad_displayed') AS impressions,
  SUM(IF(traffic='production' AND action='ad_paid_value' AND currency='USD',micros,0))/1000000 AS estimated_usd,
  COUNTIF(traffic='production' AND action='ad_paid_value' AND IFNULL(currency,'')!='USD') AS other_currency_callbacks,
  SUM(IF(traffic='production' AND action='wallet_changed' AND amount>0,amount,0)) AS earned,
  SUM(IF(traffic='production' AND action='wallet_changed' AND amount<0,-amount,0)) AS spent
FROM events
GROUP BY GROUPING SETS ((DATE_TRUNC(dt,MONTH),platform),(DATE_TRUNC(dt,MONTH)))
ORDER BY report_month,platform_scope
