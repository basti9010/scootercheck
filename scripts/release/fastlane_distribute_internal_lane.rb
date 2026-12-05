# Appended at CI runtime only — distributes an already-uploaded IPA to an internal group.
# No rebuild. No external distribution. No App Store submission.
#
# IMPORTANT: Never combine `changelog` with `skip_waiting_for_build_processing: true`.
# Fastlane then updates What-to-Test and SKIPS group distribution (seen on runs
# 47561781958 upload + 47568519575 distribute).

desc "Distribute existing TestFlight build to internal group only"
lane :distribute_internal_build do
  setup_ci if ENV["CI"]

  if ENV["ALLOW_EXTERNAL_TF"] == "true"
    UI.user_error!("External TestFlight distribution is forbidden for this path")
  end

  api_key = app_store_connect_api_key(
    key_id: ENV.fetch("APP_STORE_CONNECT_API_KEY_ID"),
    issuer_id: ENV.fetch("APP_STORE_CONNECT_API_ISSUER_ID"),
    key_content: ENV.fetch("APP_STORE_CONNECT_API_KEY_P8"),
    is_key_content_base64: ENV["APP_STORE_CONNECT_API_KEY_IS_BASE64"] == "true",
    duration: 1200,
    in_house: false
  )

  version = ENV.fetch("TF_APP_VERSION")
  build = ENV.fetch("TF_BUILD_NUMBER")
  groups = ENV.fetch("TF_INTERNAL_GROUPS").split(",").map(&:strip).reject(&:empty?)
  UI.user_error!("TF_INTERNAL_GROUPS empty") if groups.empty?

  UI.message("Distributing #{version} (#{build}) to internal groups=#{groups.inspect} (no upload, no external)")

  # Group attach ONLY — no changelog here (would skip distribution if skip_waiting).
  upload_to_testflight(
    api_key: api_key,
    app_identifier: "com.scootercheck.app",
    app_platform: "ios",
    distribute_only: true,
    app_version: version,
    build_number: build,
    groups: groups,
    distribute_external: false,
    notify_external_testers: false,
    skip_waiting_for_build_processing: false,
    skip_submission: false
  )

  UI.success("Group distribute finished for #{version} (#{build}) → #{groups.inspect}")
end
