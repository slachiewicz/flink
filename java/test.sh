set -eu
D=${SUPPORT:-/private/tmp/fl40078base}
export CLASSPATH="$(pwd)/.build/test:$D/bin:$(cat "$D/cp")"
mkdir -p .build/test
B=$(echo .src/6*/flink-runtime/src/test/java/org/apache/flink/runtime)
sed '$d' "$B/taskmanager/TaskTest.java" | sed '/^package /a\
import org.apache.flink.runtime.operators.coordination.*;
' >.build/TaskTest.java
cat java/fragment >>.build/TaskTest.java
echo '}' >>.build/TaskTest.java
for rev in 6 f; do
 R=$(echo .src/$rev*/flink-runtime/src/main/java/org/apache/flink/runtime)
 javac -proc:none -d .build/test "$R/taskmanager/Task.java" "$R/operators/coordination/"{TaskNotRunningException,SubtaskGatewayImpl}.java java/Replay.java .build/TaskTest.java "$B/operators/coordination/SubtaskGatewayImplTest.java"
 java -Doriginal=$([ "$rev" = 6 ] && echo true || echo false) -javaagent:$HOME/.m2/repository/org/mockito/mockito-core/5.25.0/mockito-core-5.25.0.jar --add-opens=java.base/java.util=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED Run taskmanager.TaskTest#replay40078 SubtaskGatewayImplTest
done
