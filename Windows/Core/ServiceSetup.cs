namespace SelectEnglish;

public enum SetupField { Endpoint, Model, Key }

public sealed record SetupIssue(SetupField Field, string Message);

public static class ServiceSetup
{
    // Uri.UserInfo cannot distinguish an empty user from no user. Uri also
    // silently defaults an empty port. Only inspect delimiters before the path.
    private static bool HasValidAuthority(string endpoint)
    {
        const string prefix = "https://";
        if (!endpoint.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) return false;
        var rest = endpoint.AsSpan(prefix.Length);
        int slash = rest.IndexOf('/');
        return slash > 0 && rest[slash - 1] != ':' && !rest[..slash].Contains('@');
    }

    // No I/O. Return fixed guidance only, never values from the form.
    public static SetupIssue? Check(string endpoint, string model, string key, out Uri? target)
    {
        target = null;
        if (!Analysis.ValidText(endpoint) || endpoint.Any(c => char.IsWhiteSpace(c) || char.IsControl(c) || c == '\\') ||
            !Uri.TryCreate(endpoint, UriKind.Absolute, out var url) || url.Scheme != "https" ||
            !HasValidAuthority(endpoint) || url.UserInfo.Length != 0 || url.Query.Length != 0 || url.Fragment.Length != 0 || url.Port < 1 ||
            !url.AbsolutePath.EndsWith("/chat/completions", StringComparison.Ordinal))
            return new(SetupField.Endpoint, "请填写以 /chat/completions 结尾的 HTTPS 地址，不含账号、空格、查询参数或片段。如指定端口，请在冒号后填写端口号。");
        // Uri defers IDN conversion until the request builder reads IdnHost.
        try { _ = url.IdnHost; }
        catch (UriFormatException)
        {
            return new(SetupField.Endpoint, "无法识别接口域名，请检查域名中的字符。");
        }
        if (!Analysis.ValidText(model) || model.Any(c => char.IsControl(c) || c is '\u2028' or '\u2029'))
            return new(SetupField.Model, "请填写服务商提供的单行模型名称。");
        if (string.IsNullOrEmpty(key) || key.Any(c => c < '!' || c > '~'))
            return new(SetupField.Key, "请填写 API 密钥，仅限可见 ASCII 字符，不能包含空格。");

        target = url;
        return null;
    }
}
