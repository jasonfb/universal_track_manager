UniversalTrackManager.configure do |config|
  config.track_ips = true
  config.track_utms = true
  config.track_user_agent = true
  #GENERATOR INSERTS CAMPAIGN COLUMN CONFIG HERE

  # config.table_prefix = 'utm'  # prefix all UTM tables (e.g., utm_campaigns, utm_browsers, utm_visits)
  # config.track_referrer = true
  # Include gclid in campaign_columns for either option.
  # config.track_gclid_present = true # record whether a click ID was present
  # config.track_gclid_value = true   # store the click ID in the gclid column
end
