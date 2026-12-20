#!/bin/zsh

set -euo pipefail

script_directory=${0:A:h}
repository_root=${script_directory:h}
team_id=${DEVELOPMENT_TEAM:-}
if [[ ! "$team_id" =~ '^[A-Z0-9]{10}$' ]]; then
  echo "環境変数 DEVELOPMENT_TEAM に署名用のチーム ID を指定してください。" >&2
  exit 1
fi

export_destination=${EXPORT_DESTINATION:-export}
case "$export_destination" in
  upload|export) destination="$export_destination" ;;
  api-upload)
    : "${ASC_API_KEY_ID:?ASC_API_KEY_ID が必要です}" "${ASC_ISSUER_ID:?ASC_ISSUER_ID が必要です}"
    destination=export
    ;;
  *) echo "EXPORT_DESTINATION は export、upload、api-upload のいずれかです。" >&2; exit 1 ;;
esac

cd "$repository_root"
release_dir=$(mktemp -d "${TMPDIR:-/tmp}/rebody.XXXXXXXX")
archive_path=${ARCHIVE_PATH:-$release_dir/ReBody.xcarchive}
export_path=${EXPORT_PATH:-$release_dir/export}
if [[ -e "$archive_path" || -L "$archive_path" || -e "$export_path" || -L "$export_path" ]]; then
  echo "出力先が存在します。新しいパスを指定してください。" >&2
  rmdir "$release_dir"
  exit 1
fi
export_options="$release_dir/ExportOptions.plist"
trap 'rm -f -- "$export_options"' EXIT

cat > "$export_options" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>destination</key>
	<string>${destination}</string>
	<key>method</key>
	<string>app-store-connect</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>teamID</key>
	<string>${team_id}</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
PLIST

xcodebuild \
  -project FutureBody.xcodeproj \
  -scheme FutureBody \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$archive_path" \
  -allowProvisioningUpdates \
  -jobs 1 \
  DEVELOPMENT_TEAM="$team_id" \
  archive

xcodebuild \
  -exportArchive \
  -archivePath "$archive_path" \
  -exportPath "$export_path" \
  -exportOptionsPlist "$export_options" \
  -allowProvisioningUpdates

if [[ "$export_destination" == "upload" ]]; then
  echo "App Store Connectへのアップロードが完了しました。"
  exit 0
fi

ipa_path=$(find "$export_path" -maxdepth 1 -type f -name '*.ipa' -print -quit)
if [[ -z "$ipa_path" ]]; then
  echo "IPAが見つかりません。"
  exit 1
fi

echo "IPA: $ipa_path"

if [[ "$export_destination" == "api-upload" ]]; then
  xcrun altool \
    --upload-app \
    --type ios \
    --file "$ipa_path" \
    --apiKey "$ASC_API_KEY_ID" \
    --apiIssuer "$ASC_ISSUER_ID"
fi
