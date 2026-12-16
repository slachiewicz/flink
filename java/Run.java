import org.junit.platform.launcher.core.LauncherFactory;
import org.junit.platform.launcher.core.LauncherDiscoveryRequestBuilder;
import org.junit.platform.launcher.listeners.SummaryGeneratingListener;
import static org.junit.platform.engine.discovery.DiscoverySelectors.*;

public class Run {
    public static void main(String[] args) {
        String root = "org.apache.flink.runtime.";
        var request = LauncherDiscoveryRequestBuilder.request().filters(org.junit.platform.launcher.EngineFilter.includeEngines("junit-jupiter")).selectors(
                selectMethod(root + "taskmanager.TaskTest#replay40078"),
                selectClass(root + "operators.coordination.SubtaskGatewayImplTest")).build();
        var listener = new SummaryGeneratingListener();
        LauncherFactory.create().execute(request, listener);
        var scheduler = LauncherDiscoveryRequestBuilder.request().filters(org.junit.platform.launcher.EngineFilter.includeEngines("junit-jupiter")).selectors(
                selectMethod(root + "operators.coordination.OperatorCoordinatorSchedulerTest#replayScheduler")).build();
        var second = new SummaryGeneratingListener();
        LauncherFactory.create().execute(scheduler, second);
        var summary = listener.getSummary();
        var writer = new java.io.PrintWriter(System.out, true);
        summary.printTo(writer);
        summary.printFailuresTo(writer);
        second.getSummary().printTo(writer);
        second.getSummary().printFailuresTo(writer);
        if (second.getSummary().getTestsSucceededCount()!=1) System.exit(1);
        if (summary.getTotalFailureCount() != 0 || summary.getTestsSucceededCount() != 9)
            System.exit(1);
    }
}
