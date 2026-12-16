set -eu
deps=$(python3 java/deps.py)
agent=$(echo "$deps" | tr ':' '\n' | grep '/mockito-core-5.25.0.jar$')
mkdir -p .build
B=$(echo .src/6*/flink-runtime/src/test/java/org/apache/flink/runtime)
sed '$d' "$B/taskmanager/TaskTest.java" | sed '/^package /a\
import org.apache.flink.runtime.operators.coordination.*;
' >.build/TaskTest.java
cat java/fragment >>.build/TaskTest.java
echo '}' >>.build/TaskTest.java
sed -e '$d' -e 's/TestRestartBackoffTimeStrategy(true, 0)/TestRestartBackoffTimeStrategy(Boolean.getBoolean("restart"), 0)/' -e 's/storeCheckpointMetadataWithoutExclusiveDir/storeCheckpointMetadata/' "$B/operators/coordination/OperatorCoordinatorSchedulerTest.java" >.build/OperatorCoordinatorSchedulerTest.java
cat java/scheduler >>.build/OperatorCoordinatorSchedulerTest.java
echo '}' >>.build/OperatorCoordinatorSchedulerTest.java
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R .src/6*/flink-runtime "$tmp/"
(cd "$tmp" && git apply --no-index "$OLDPWD/java/propagate.patch")
for rev in ${VARIANTS:-6 f candidate ordered}; do
 echo "$rev"
 if [ "$rev" = ordered ]; then
 (cd "$tmp" && git apply --no-index "$OLDPWD/java/ordered.patch")
 fi
 if [ "$rev" = candidate ] || [ "$rev" = ordered ]; then
 R="$tmp/flink-runtime/src/main/java/org/apache/flink/runtime"
 else
 R=$(echo .src/$rev*/flink-runtime/src/main/java/org/apache/flink/runtime)
 fi
 export CLASSPATH="$tmp/$rev:$deps"
 mkdir -p "$tmp/$rev"
 M=$(echo .src/6*/flink-runtime/src/main/java/org/apache/flink/runtime)
 javac -proc:none -d "$tmp/$rev" java/Run.java .build/OperatorCoordinatorSchedulerTest.java "$M/operators/coordination/ExecutionSubtaskAccess.java" "$M"/{deployment/ResultPartitionDeploymentDescriptor,execution/Environment,taskmanager/RuntimeEnvironment,operators/coordination/SubtaskAccess,operators/coordination/util/IncompleteFuturesTracker}.java "$B/taskmanager/TestTaskBuilder.java" "$R/taskmanager/Task.java" "$R/operators/coordination/"{TaskNotRunningException,SubtaskGatewayImpl}.java java/Replay.java .build/TaskTest.java "$B/operators/coordination/SubtaskGatewayImplTest.java"
 java -Drestart=${RESTART:-false} -Dvariant=${EXPECT:-$rev} -Doriginal=$([ "$rev" != f ] && echo true || echo false) -javaagent:"$agent" --add-opens=java.base/java.util=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED Run
done
