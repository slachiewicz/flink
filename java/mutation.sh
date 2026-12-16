set -eu
mkdir -p reports
if VARIANTS=candidate EXPECT=ordered bash java/test.sh >reports/java-mutation.log 2>&1; then
    echo "Missing publication survived"
    exit 1
fi
grep -q 'SerializedThrowable' reports/java-mutation.log
grep -q 'Replay.check' reports/java-mutation.log
grep -q 'replayScheduler' reports/java-mutation.log
grep -q 'was lost' reports/java-mutation.log
echo "Both the gateway and scheduler detected missing early publication"
