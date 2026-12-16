package org.apache.flink.runtime.operators.coordination;

import org.apache.flink.runtime.concurrent.ComponentMainThreadExecutorServiceAdapter;
import org.apache.flink.runtime.messages.Acknowledge;
import org.apache.flink.runtime.operators.coordination.util.IncompleteFuturesTracker;
import java.util.concurrent.CompletableFuture;
import static org.mockito.Mockito.*;
import static org.assertj.core.api.Assertions.assertThat;

public class Replay {
    static Throwable early;
    static class Event implements OperatorEvent {
        final boolean tolerant;
        Event(boolean tolerant) { this.tolerant = tolerant; }
        public boolean isLossTolerant() { return tolerant; }
    }

    public static void check(Throwable rejection, boolean tolerant, boolean escalate) {
        check(rejection, tolerant, escalate, false);
    }

    public static void check(Throwable rejection, boolean tolerant, boolean escalate, boolean gap) {
        if (gap) early = rejection;
        SubtaskAccess access = mock(SubtaskAccess.class);
        when(access.hasSwitchedToRunning()).thenReturn(CompletableFuture.completedFuture(null));
        when(access.isStillRunning()).thenReturn(true);
        CompletableFuture<Acknowledge> rpc = new CompletableFuture<>();
        when(access.createEventSendAction(any())).thenReturn(() -> rpc);
        IncompleteFuturesTracker tracker = new IncompleteFuturesTracker();
        SubtaskGatewayImpl gateway = new SubtaskGatewayImpl(access,
                ComponentMainThreadExecutorServiceAdapter.forMainThread(), tracker);
        CompletableFuture<Acknowledge> result = gateway.sendEvent(new Event(tolerant));
        var pending = tracker.getCurrentIncompleteAndReset();
        assertThat(pending).hasSize(1);
        assertThat(result).isNotDone();
        rpc.completeExceptionally(rejection);
        assertThat(result).isCompletedExceptionally();
        assertThat(pending.iterator().next().isCompletedExceptionally()).isEqualTo(!tolerant);
        verify(access, times(escalate ? 1 : 0)).triggerTaskFailover(any(Throwable.class));
        if (escalate && !"missing".equals(rejection.getMessage())) {
            var capture = org.mockito.ArgumentCaptor.forClass(Throwable.class);
            verify(access).triggerTaskFailover(capture.capture());
            if ("ordered".equals(System.getProperty("variant")) || (!gap && "candidate".equals(System.getProperty("variant")))) {
                assertThat(capture.getValue()).isInstanceOf(org.apache.flink.util.SerializedThrowable.class)
                        .hasMessageContaining("application");
            } else {
                assertThat(capture.getValue()).hasCause(rejection);
                assertThat(rejection.getCause()).isNull();
            }
        }
        assertThat(tracker.getCurrentIncompleteAndReset()).isEmpty();
        System.out.println("tolerant=" + tolerant + " escalated=" + escalate + " " + rejection);
    }
}
