namespace SelectEnglish;

internal static class SetupChecks
{
    public static void Run()
    {
        const string endpoint = "https://provider.invalid:8443/v1/chat/completions";
        const string model = "demo-model";
        const string key = "only-synthetic!";
        static void Reject(SetupField field, string url, string name, string secret)
        {
            var problem = ServiceSetup.Check(url, name, secret, out var target);
            if (target != null || problem?.Field != field || problem.Message.Contains(key) ||
                problem.Message.Contains("provider.invalid") || problem.Message.Contains(model))
                throw new Exception("Setup field targeting or redaction failed");
        }
        foreach (var bad in new[] { "", "http://provider.invalid/chat/completions", endpoint + "?key=" + key,
                 endpoint + "#fragment", endpoint.Replace("8443", "0"), endpoint.Replace("v1", "v 1"),
                 endpoint.Replace("v1", "a\\b"), endpoint.Replace("v1", "a\nb"), endpoint.Replace("v1", "\ud800"),
                 endpoint.Replace("provider", "user@provider"), endpoint + "/",
                 endpoint.Replace("provider", "@provider"), endpoint.Replace("8443", ""),
                 "https://[::1]:/chat/completions", "https://a\uff0fb.invalid/chat/completions",
                 "https://\u0301demo.invalid/chat/completions" })
            Reject(SetupField.Endpoint, bad, "", "");
        foreach (var bad in new[] { "", " ", "x\0y", "x\ny", "\udc00" })
            Reject(SetupField.Model, endpoint, bad, "");
        foreach (var bad in new[] { "", " ", "a b", "中文", "x\u007f", "x\r\ny" })
            Reject(SetupField.Key, endpoint, model, bad);
        foreach (var valid in new[] { endpoint, "https://[::1]:443/chat/completions",
                 "https://[::1]/chat/completions", "HTTPS://例子.invalid:9443/@org/chat/completions",
                 "https://provider.invalid/v1:/chat/completions", "https://provider.invalid/v%201/chat/completions" })
            if (ServiceSetup.Check(valid, "模型 1", "!~", out var target) != null || target != new Uri(valid))
                throw new Exception("Lost a supported configuration");
        Console.WriteLine("PASS: offline service settings, field priority, target and redaction");
    }
}
