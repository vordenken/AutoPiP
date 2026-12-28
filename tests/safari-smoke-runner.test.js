const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const runner = fs.readFileSync(
    path.join(__dirname, '..', 'scripts', 'run_safari_smoke.sh'),
    'utf8'
);

test('Safari smoke runner owns its real-app preflight and YouTube setup', () => {
    const preflight = runner.indexOf('pluginkit", "-m", "-A", "-D", "-v", "-i"');
    const testRun = runner.indexOf('xcodebuild test -quiet');

    assert.ok(preflight >= 0 && preflight < testRun);
    assert.match(runner, /--report-safari-extension-state/);
    assert.match(runner, /AUTOPIP_EXTENSION_ENABLED=true/);
    assert.match(runner, /AutoPiP's current Xcode extension is disabled in Safari/);
    assert.match(runner, /DEFAULT_YOUTUBE_URL="https:\/\/www\.youtube\.com\/watch\?v=M7lc1UVf-VE&autoplay=1"/);
    assert.match(runner, /TEST_RUNNER_AUTOPIP_YOUTUBE_URL="\$\{AUTOPIP_YOUTUBE_URL:-\$DEFAULT_YOUTUBE_URL\}"/);
    assert.doesNotMatch(runner, /mute=1/);
    assert.doesNotMatch(runner, /set volume|osascript/);
    assert.ok(runner.includes('"$EXPECTED_APP/Contents/MacOS/AutoPiP"'));
    assert.match(runner, /filecmp\.cmp\(source, target, shallow=False\)/);
    assert.match(runner, /Build\/Products\/Debug\/AutoPiP\.app/);
    assert.match(runner, /trap 'exit 130' INT/);
    assert.match(runner, /trap 'exit 143' TERM/);
    assert.match(runner, /trap 'exit 129' HUP/);
    assert.match(runner, /AUTOPIP_PREFLIGHT_ONLY/);
});