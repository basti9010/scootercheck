# Appended at CI runtime only — not part of product/Fastlane pin tree.
require "digest"

desc "Upload an already-signed IPA (internal TestFlight only; no rebuild)"
lane :upload_verified_ipa do
  setup_ci if ENV["CI"]

  ipa = ENV.fetch("VERIFIED_IPA_PATH")
  UI.user_error!("VERIFIED_IPA_PATH missing or not a file: #{ipa}") unless File.file?(ipa)

  expected_sha = ENV.fetch("EXPECTED_IPA_SHA256").downcase.strip
  actual_sha = Digest::SHA256.file(ipa).hexdigest
  unless actual_sha == expected_sha
    UI.user_error!("IPA SHA-256 mismatch: actual=#{actual_sha} expected=#{expected_sha}")
  end
  UI.success("IPA SHA-256 matches expected (#{actual_sha})")

  api_key = app_store_connect_api_key(
    key_id: ENV.fetch("APP_STORE_CONNECT_API_KEY_ID"),
    issuer_id: ENV.fetch("APP_STORE_CONNECT_API_ISSUER_ID"),
    key_content: ENV.fetch("APP_STORE_CONNECT_API_KEY_P8"),
    is_key_content_base64: ENV["APP_STORE_CONNECT_API_KEY_IS_BASE64"] == "true",
    duration: 1200,
    in_house: false
  )

  if ENV["ALLOW_EXTERNAL_TF"] == "true"
    UI.user_error!("External TestFlight distribution is forbidden for this internal release path")
  end

  build_number = ENV["TF_BUILD_NUMBER"].to_s.strip
  groups = (ENV["TF_INTERNAL_GROUPS"] || "Tester").split(",").map(&:strip).reject(&:empty?)
  UI.user_error!("TF_INTERNAL_GROUPS empty") if groups.empty?

  UI.message("Uploading verified IPA CFBundleVersion=#{build_number} → internal groups=#{groups.inspect} (no rebuild)")

  # IMPORTANT: skip_waiting_for_build_processing:true + changelog skips group
  # distribution. Wait for processing so groups are attached for installability.
  upload_to_testflight(
    api_key: api_key,
    app_identifier: "com.scootercheck.app",
    app_platform: "ios",
    ipa: ipa,
    groups: groups,
    distribute_external: false,
    notify_external_testers: false,
    submit_beta_review: false,
    reject_build_waiting_for_review: true,
    skip_waiting_for_build_processing: false,
    changelog: ENV["TESTFLIGHT_CHANGELOG"] || "ScooterCheck internal TestFlight"
  )

  UI.success("Internal TestFlight upload + group distribute finished for build=#{build_number}")
end
