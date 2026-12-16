package org.apache.flink.runtime.operators.coordination;

import org.apache.flink.runtime.concurrent.ComponentMainThreadExecutorServiceAdapter;
import org.apache.flink.runtime.messages.Acknowledge;
import org.apache.flink.runtime.operators.coordination.util.IncompleteFuturesTracker;
import java.util.concurrent.CompletableFuture;
import static org.mockito.Mockito.*;
import static org.assertj.core.api.Assertions.assertThat;

public class Replay {
    static class Event implements OperatorEvent {
        final boolean tolerant;
        Event(boolean tolerant) { this.tolerant = tolerant; }
        public boolean isLossTolerant() { return tolerant; }
    }

    public static void check(Throwable rejection, boolean tolerant, boolean escalate) {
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
        System.out.println("tolerant=" + tolerant + " escalated=" + escalate + " " + rejection);
    }
}
