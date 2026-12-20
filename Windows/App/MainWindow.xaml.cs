using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace SelectEnglish;

public partial class MainWindow : Window
{
    private readonly AnalysisClient client = new();
    private readonly Favorites favorites = new(Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SelectEnglish"));
    private SelectionHotkey? hotkey;
    private CancellationTokenSource? pending;
    private Analysis? result;
    private Favorite[] rows = [];

    public MainWindow()
    {
        InitializeComponent();
        Model.TextChanged += (_, _) => InvalidateWork();
        KeyBox.PasswordChanged += (_, _) => InvalidateWork();
        Tabs.SelectionChanged += (sender, e) =>
        {
            if (e.OriginalSource == Tabs && Library.IsSelected) Reload(sender, e);
        };
        PreviewKeyDown += (_, e) =>
        {
            if (Tabs.SelectedIndex != 0 || e.Key != Key.Enter || Keyboard.Modifiers != ModifierKeys.Control) return;
            e.Handled = true;
            if (!e.IsRepeat) Translate(this, e);
        };
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        hotkey = new(this, text =>
        {
            Present();
            Source.Text = text;
            Translate(this, new RoutedEventArgs());
        }, message =>
        {
            InvalidateWork();
            Present();
            Status.Text = message;
        });
        Shortcut.Text = hotkey.Registered ? "选中英文后按 Ctrl+Alt+T 自动分析" : "快捷键不可用，请手动输入";
    }

    private void Present()
    {
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Tabs.SelectedIndex = 0;
        Activate();
    }

    private void InvalidateWork()
    {
        hotkey?.Cancel();
        var previous = pending;
        pending = null;
        previous?.Cancel();
        Stop.IsEnabled = false;
        if (previous != null) Status.Text = "已取消分析。";
    }

    private void SourceChanged(object sender, TextChangedEventArgs e)
    {
        InvalidateWork();
        Output.Clear();
        result = null;
        Save.IsEnabled = false;
    }

    private void EndpointChanged(object sender, TextChangedEventArgs e)
    {
        InvalidateWork();
        KeyBox.Clear();
    }

    private void Example(object sender, RoutedEventArgs e) =>
        Source.Text = "A little curiosity can open doors.";

    private void Cancel(object sender, RoutedEventArgs e) => InvalidateWork();

    private void ReturnToReading(object sender, RoutedEventArgs e)
    {
        Tabs.SelectedIndex = 0;
        Source.Focus();
        Status.Text = "按 Ctrl+Enter 翻译。服务信息将在首次请求时验证。";
    }

    private async void Translate(object sender, RoutedEventArgs e)
    {
        InvalidateWork();
        result = null;
        Save.IsEnabled = false;
        Output.Clear();
        using var request = new CancellationTokenSource();
        pending = request;
        Stop.IsEnabled = true;
        Status.Text = "正在分析…";
        try
        {
            var answer = await client.AnalyzeAsync(Endpoint.Text.Trim(), Model.Text.Trim(),
                KeyBox.Password, Source.Text, request.Token);
            if (pending != request) return;
            result = answer;
            Output.Text = Format(answer);
            Save.IsEnabled = true;
            Status.Text = "分析完成，可收藏本次结果。";
        }
        catch (Exception error)
        {
            if (pending == request)
                Status.Text = error is InvalidOperationException ? error.Message : "分析失败，请检查服务设置。";
        }
        finally
        {
            if (pending == request)
            {
                pending = null;
                Stop.IsEnabled = false;
            }
        }
    }

    private static string Format(Analysis a)
    {
        var words = a.Vocabulary.Select(v => $"{v.Word}   {v.PartOfSpeech}   {v.Meaning}");
        var phrases = a.Expressions.Select(x => $"{x.Phrase}   {x.Meaning}\n{x.Usage}\n{x.Example}");
        return $"译文\n{a.Translation}\n\n生词\n{string.Join("\n", words.DefaultIfEmpty("无"))}" +
               $"\n\n整句解释\n{a.SentenceExplanation}\n\n固定表达\n{string.Join("\n\n", phrases.DefaultIfEmpty("无"))}";
    }

    private void SaveFavorite(object sender, RoutedEventArgs e)
    {
        if (result is not null && RefreshRows(() => favorites.Add(Source.Text, result)))
        {
            Save.IsEnabled = false;
            Status.Text = "已保存到本机收藏。";
        }
    }

    private void RemoveFavorite(object sender, RoutedEventArgs e)
    {
        if (Entries.SelectedItem is Favorite item &&
            MessageBox.Show(this, "删除选中的收藏？", "我的收藏", MessageBoxButton.YesNo,
                MessageBoxImage.Question, MessageBoxResult.No) == MessageBoxResult.Yes)
            RefreshRows(() => favorites.Remove(item));
    }

    private void Reload(object sender, RoutedEventArgs e) => RefreshRows(favorites.Read);

    private bool RefreshRows(Func<Favorite[]> read)
    {
        try
        {
            rows = read();
            Filter(this, null);
            return true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            Status.Text = "收藏文件正忙、损坏或已变化。请检查文件后重新读取。";
            return false;
        }
    }

    private void Filter(object sender, TextChangedEventArgs? e)
    {
        var selected = Entries.SelectedItem as Favorite;
        var query = Query.Text.Trim();
        var matches = rows.Where(row => query.Length == 0 ||
            row.Source.Contains(query, StringComparison.OrdinalIgnoreCase) ||
            Format(row.Result).Contains(query, StringComparison.OrdinalIgnoreCase)).ToArray();
        Entries.ItemsSource = matches;
        Entries.SelectedItem = matches.FirstOrDefault(row => row.Id == selected?.Id) ?? matches.FirstOrDefault();
        if (matches.Length == 0) Detail.Text = rows.Length == 0 ? "还没有收藏。" : "没有匹配项。";
        if (Library.IsSelected) Status.Text = $"找到 {matches.Length} 条，共 {rows.Length} 条收藏。";
    }

    private void SelectFavorite(object sender, SelectionChangedEventArgs e)
    {
        if (Entries.SelectedItem is Favorite item) Detail.Text = item.Source + "\n\n" + Format(item.Result);
    }

    protected override void OnClosed(EventArgs e)
    {
        InvalidateWork();
        hotkey?.Dispose();
        client.Dispose();
        base.OnClosed(e);
    }
}
