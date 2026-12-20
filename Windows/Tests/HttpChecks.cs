using System.Net;
using System.Text;
using System.Text.Json;

namespace SelectEnglish;

internal static class HttpChecks
{
    private const string Endpoint = "https://provider.invalid/v1/chat/completions";
    private const string Source = "  We enjoy coffee.\r\n";
    private const string Key = "synthetic-test-token";

    private sealed class FakeHandler : HttpMessageHandler
    {
        public string ExpectedSource = Source;
        public int Calls;
        public HttpStatusCode Status = HttpStatusCode.OK;
        public byte[] Bytes = [];
        public bool Stall;
        public TaskCompletionSource Started = new(TaskCreationOptions.RunContinuationsAsynchronously);

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Calls++;
            if (request.RequestUri?.AbsoluteUri != Endpoint || request.Method != HttpMethod.Post ||
                request.Headers.Authorization?.ToString() != "Bearer " + Key)
                throw new Exception("Unexpected request or credential target");
            string body = await request.Content!.ReadAsStringAsync(ct);
            using var parsed = JsonDocument.Parse(body);
            var message = parsed.RootElement.GetProperty("messages")[1].GetProperty("content").GetString();
            using var content = JsonDocument.Parse(message!);
            if (content.RootElement.GetProperty("source_text").GetString() != ExpectedSource || body.Contains(Key) ||
                parsed.RootElement.GetProperty("stream").GetBoolean() || parsed.RootElement.TryGetProperty("thinking", out _))
                throw new Exception("Source or provider options changed");
            Started.TrySetResult();
            if (Stall) await Task.Delay(Timeout.Infinite, ct);
            return new HttpResponseMessage(Status)
            {
                Content = new StreamContent(new MemoryStream(Bytes)),
                Headers = { Location = new Uri("https://redirect.invalid/") }
            };
        }
    }

    public static async Task RunAsync()
    {
        var handler = new FakeHandler();
        using var client = new AnalysisClient(handler);
        Task<Analysis> Send(string endpoint = Endpoint, string key = Key, string source = Source,
                            CancellationToken token = default) =>
            client.AnalyzeAsync(endpoint, "deepseek-flash", key, source, token);

        async Task Reject(Task<Analysis> task)
        {
            try { await task; }
            catch (InvalidOperationException e) when (!e.Message.Contains(Key) && !e.Message.Contains(Source)) { return; }
            throw new Exception("Unexpected acceptance or unredacted response");
        }

        foreach (string url in new[] { "http://example.invalid/chat/completions", Endpoint + "?a", Endpoint + "#a",
                                       "https://user@provider.invalid/chat/completions", "https://provider.invalid/" })
            await Reject(Send(url));
        await Reject(Send(key: Key + "\r\nInjected"));
        await Reject(Send(source: "  "));
        await Reject(Send(source: new string('x', 19999) + "😀"));
        if (handler.Calls != 0) throw new Exception("Invalid request reached HTTP");

        handler.Bytes = Encoding.UTF8.GetBytes(Key);
        handler.Status = HttpStatusCode.TemporaryRedirect;
        await Reject(Send());
        handler.Status = HttpStatusCode.Unauthorized;
        await Reject(Send());
        if (handler.Calls != 2) throw new Exception("Extra request");
        handler.Status = HttpStatusCode.OK;
        await Reject(Send());
        static byte[] Envelope(string content) => JsonSerializer.SerializeToUtf8Bytes(new
            { choices = new[] { new { message = new { content } } } });
        var analysis = new Analysis("我们喜欢咖啡。", "陈述句", [new("coffee", "n", "咖啡")], []);
        handler.Bytes = Envelope(JsonSerializer.Serialize(analysis with { Vocabulary = [new("tea", "n", "茶")] }));
        await Reject(Send());
        handler.Bytes = Envelope("{}");
        await Reject(Send());
        handler.Bytes = Envelope(JsonSerializer.Serialize(analysis with { Vocabulary = [new("off", "adv", "离开")] }));
        await Reject(Send());
        byte[] noWords = Envelope(JsonSerializer.Serialize(analysis with { Vocabulary = [] }));
        foreach (var (input, term) in new[] {
            ("“Coffee!”", "coffee"), ("C++.", "C++"), ("C#", "C#"), (".NET", ".NET"),
            ("3D", "3d"), ("(well-known)", "well-known"), ("we’re", "we’re"),
            ("cafe\u0301", "café"), ("𐐀", "𐐀"), ("  'read'  ", "read")
        })
        {
            handler.ExpectedSource = input;
            handler.Bytes = noWords;
            await Reject(Send(source: input));
            handler.Bytes = Envelope(JsonSerializer.Serialize(analysis with { Vocabulary = [new(term, "n", "释义")] }));
            if ((await Send(source: input)).Vocabulary.Single().Word != term) throw new Exception("Word rewritten");
        }
        handler.Bytes = noWords;
        foreach (string fragment in new[] { "123", "go away", "a/b", "a,b", "a--b", "..." })
        {
            handler.ExpectedSource = fragment;
            await Send(source: fragment);
        }
        handler.ExpectedSource = Source;
        string validJson = JsonSerializer.Serialize(analysis, JsonSerializerOptions.Web);
        handler.Bytes = Envelope(validJson.Insert(1, "\"translation\":\"contradiction\","));
        await Reject(Send());
        string validEnvelope = Encoding.UTF8.GetString(Envelope(validJson));
        handler.Bytes = Encoding.UTF8.GetBytes(validEnvelope.Insert(1, "\"choices\":[],"));
        await Reject(Send());
        handler.Bytes = Encoding.UTF8.GetBytes(validEnvelope.Insert(1, "\"extra\":true,"));
        if ((await Send()).Translation != analysis.Translation) throw new Exception("Provider metadata rejected");
        byte[] payload = Envelope("```json\r\n" + JsonSerializer.Serialize(analysis, JsonSerializerOptions.Web) + "\r\n```");
        handler.Bytes = new byte[8 * 1024 * 1024];
        payload.CopyTo(handler.Bytes, 0);
        Array.Fill(handler.Bytes, (byte)' ', payload.Length, handler.Bytes.Length - payload.Length);
        if ((await Send()).Translation != analysis.Translation) throw new Exception("Exact limit failed");
        Array.Resize(ref handler.Bytes, handler.Bytes.Length + 1);
        handler.Bytes[^1] = (byte)' ';
        await Reject(Send());

        handler.Started = new(TaskCreationOptions.RunContinuationsAsynchronously);
        handler.Stall = true;
        using var cancellation = new CancellationTokenSource();
        var pending = Send(token: cancellation.Token);
        await handler.Started.Task.WaitAsync(TimeSpan.FromSeconds(5));
        cancellation.Cancel();
        try { await pending.WaitAsync(TimeSpan.FromSeconds(5)); throw new Exception("Cancellation ignored"); }
        catch (OperationCanceledException) when (pending.IsCanceled) { }
        Console.WriteLine("PASS: offline HTTPS request, redaction, analysis, size and cancellation");
    }
}
