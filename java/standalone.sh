set -eu
python3 sources.py
deps=$(python3 java/deps.py)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R .src/6*/flink-runtime "$tmp/"
(cd "$tmp" && git apply --no-index "$OLDPWD/java/assignee-test.patch")
testfile="$tmp/flink-runtime/src/test/java/org/apache/flink/runtime/operators/coordination/OperatorCoordinatorSchedulerTest.java"
sed 's/storeCheckpointMetadataWithoutExclusiveDir/storeCheckpointMetadata/' "$testfile" >"$tmp/OperatorCoordinatorSchedulerTest.java"
cat >"$tmp/Only.java" <<'JAVA'
import org.junit.platform.launcher.core.*;
import org.junit.platform.launcher.listeners.SummaryGeneratingListener;
import static org.junit.platform.engine.discovery.DiscoverySelectors.selectMethod;
class Only {
    public static void main(String[] args) {
        var request = LauncherDiscoveryRequestBuilder.request()
            .filters(org.junit.platform.launcher.EngineFilter.includeEngines("junit-jupiter"))
            .selectors(selectMethod("org.apache.flink.runtime.operators.coordination.OperatorCoordinatorSchedulerTest#failedTaskEventRejectionDoesNotMaskDelayedFailureReport")).build();
        var result = new SummaryGeneratingListener();
        LauncherFactory.create().execute(request,result);
        var writer = new java.io.PrintWriter(System.out,true);
        result.getSummary().printTo(writer);
        result.getSummary().printFailuresTo(writer);
        if (result.getSummary().getTestsSucceededCount()!=1) System.exit(1);
    }
}
JAVA
mkdir -p reports
for rev in 6 f; do
    mkdir "$tmp/$rev"
    export CLASSPATH="$tmp/$rev:$deps"
    base=$(echo .src/6*/flink-runtime/src/main/java/org/apache/flink/runtime/operators/coordination)
    variant=$(echo .src/$rev*/flink-runtime/src/main/java/org/apache/flink/runtime/operators/coordination)
    javac -proc:none -d "$tmp/$rev" "$tmp"/*.java "$base"/{SubtaskAccess,ExecutionSubtaskAccess,util/IncompleteFuturesTracker}.java "$variant"/{SubtaskGatewayImpl,TaskNotRunningException}.java
    log=reports/standalone-$rev.log
    rc=0
    java --add-opens=java.base/java.util=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED Only >"$log" 2>&1 || rc=$?
    if [ "$rev" = 6 ]; then
        test "$rc" = 1
        grep -q 'RUNNING' "$log"
        grep -q 'FAILED' "$log"
        grep -q 'AssertionFailedError' "$log"
    else
        test "$rc" = 0
    fi
    echo "$rev matched the expected scheduler outcome"
done
