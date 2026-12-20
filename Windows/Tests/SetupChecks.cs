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
        // Every combination of populated valid/invalid fields, including secrets
        // that must never appear in guidance for an earlier field.
        foreach (bool validAddress in new[] { false, true })
        foreach (bool validName in new[] { false, true })
        foreach (bool validKey in new[] { false, true })
        {
            string url = validAddress ? endpoint : endpoint + "?key=" + key;
            string name = validName ? model : model + "\nextra";
            string secret = validKey ? key : key + " extra";
            if (!validAddress) Reject(SetupField.Endpoint, url, name, secret);
            else if (!validName) Reject(SetupField.Model, url, name, secret);
            else if (!validKey) Reject(SetupField.Key, url, name, secret);
            else if (ServiceSetup.Check(url, name, secret, out var target) != null || target != new Uri(endpoint))
                throw new Exception("Corrected settings still rejected");
        }
        foreach (var bad in new[] { "", "http://provider.invalid/chat/completions", endpoint + "?key=" + key,
                 endpoint + "#fragment", endpoint.Replace("8443", "0"), endpoint.Replace("v1", "v 1"),
                 endpoint.Replace("v1", "a\\b"), endpoint.Replace("v1", "a\nb"), endpoint.Replace("v1", "\ud800"),
                 endpoint.Replace("provider", "user@provider"), endpoint + "/",
                 endpoint.Replace("provider", "@provider"), endpoint.Replace("8443", ""),
                 "https://[::1]:/chat/completions", "https://a\uff0fb.invalid/chat/completions",
                 "https://\u0301demo.invalid/chat/completions" })
            Reject(SetupField.Endpoint, bad, "", "");
        foreach (var bad in new[] { "", " ", "x\0y", "x\ny", "m\u0085x", "m\u2028x", "m\u2029x", "\udc00" })
            Reject(SetupField.Model, endpoint, bad, "");
        foreach (var bad in new[] { "", " ", "a b", "中文", "x\u007f", "x\r\ny" })
            Reject(SetupField.Key, endpoint, model, bad);
        foreach (var valid in new[] { endpoint, "https://[::1]:443/chat/completions",
                 "https://[::1]/chat/completions", "HTTPS://例子.invalid:9443/@org/chat/completions",
                 "https://provider.invalid/v1:/chat/completions", "https://provider.invalid/v%201/chat/completions" })
            if (ServiceSetup.Check(valid, "模型 1 🚀", "!~", out var target) != null || target != new Uri(valid))
                throw new Exception("Lost a supported configuration");
        Console.WriteLine("PASS: offline service settings, field priority, target and redaction");
    }
}
