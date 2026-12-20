using System.Collections.Concurrent;

namespace SelectEnglish;

internal static class SearchPublicationChecks
{
    // Distinct contexts on one queue keep the outer await from running inline.
    private sealed class Posted(BlockingCollection<Action> queue) : SynchronizationContext
    {
        public override void Post(SendOrPostCallback callback, object? state) => queue.Add(() => callback(state));
    }

    public static void Run()
    {
        using var queue = new BlockingCollection<Action>();
        var original = SynchronizationContext.Current;
        void Step()
        {
            if (!queue.TryTake(out var next, TimeSpan.FromSeconds(5))) throw new TimeoutException("Search callback");
            SynchronizationContext.SetSynchronizationContext(new Posted(queue));
            next();
        }

        try
        {
            SynchronizationContext.SetSynchronizationContext(new Posted(queue));
            var search = new FavoriteSearch();
            var row = new Favorite(Guid.NewGuid(), DateTimeOffset.UnixEpoch, "needle", new("译文", "解释", [], []));
            Favorite[] rows = [row, row with { Id = Guid.NewGuid(), Source = "other" }];
            List<int> bindings = [];
            async Task Refresh(string query) => await search.FindAsync(rows, query, true, matches =>
            {
                if (search.Busy || (matches.Length == 1 && search.MatchHint(matches, 0, row) != (LearningSection.Original, "匹配原文")))
                    throw new Exception("Search rows and hints were not published together");
                bindings.Add(matches.Length);
            });

            var pending = Refresh("needle");
            while (search.Busy) Step();
            if (!Refresh("").IsCompletedSuccessfully) throw new Exception("Clear was not synchronous");
            while (!pending.IsCompleted) Step();
            pending.GetAwaiter().GetResult();
            if (!bindings.SequenceEqual([1, 2])) throw new Exception("Delayed result replaced a cleared search");

            var canceled = Refresh("needle");
            search.Cancel();
            while (!canceled.IsCompleted) Step();
            canceled.GetAwaiter().GetResult();
            if (bindings.Count != 2) throw new Exception("Canceled search rebound the list");
            // Do not pump the queue until the replacement owns the result. This
            // works even if the debounce expires while the test thread is paused.
            var longBlank = Refresh(new string('\u3000', 1025));
            if (!search.Busy || longBlank.IsCompleted) throw new Exception("Long blank bypassed debounce");
            if (!Refresh(new string('\u3000', 1024)).IsCompletedSuccessfully || search.Busy)
                throw new Exception("Short blank was not synchronous");
            while (!longBlank.IsCompleted) Step();
            longBlank.GetAwaiter().GetResult();
            if (!bindings.SequenceEqual([1, 2, 2])) throw new Exception("Superseded blank rebound the list");
            Console.WriteLine("PASS: queued search completion, synchronous clear, blank boundary and cancellation");
        }
        finally { SynchronizationContext.SetSynchronizationContext(original); }
    }
}
