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
    private readonly ReadingWork work = new();
    private ReadingSource? captured;
    private (ReadingSource Source, Analysis Answer)? result;
    private readonly FavoriteLoader loader;
    private readonly FavoriteSearch search = new();
    private Favorite[] rows = [];
    private bool libraryFailed;
    private bool backingUp;

    public MainWindow()
    {
        loader = new FavoriteLoader(favorites.Read);
        InitializeComponent();
        Model.TextChanged += (_, _) => InvalidateWork();
        KeyBox.PasswordChanged += (_, _) => InvalidateWork();
        Tabs.SelectionChanged += (sender, e) =>
        {
            if (e.OriginalSource != Tabs) return;
            if (Library.IsSelected) Reload(sender, e);
            else
            {
                loader.Cancel();
                search.Cancel();
            }
        };
        PreviewKeyDown += (_, e) =>
        {
            if (work.Busy && e.Key == Key.Escape && Keyboard.Modifiers == ModifierKeys.None)
            {
                e.Handled = true;
                InvalidateWork();
                return;
            }
            if (Library.IsSelected)
            {
                NavigateLibrary(e);
                return;
            }
            if (Tabs.SelectedIndex != 0 || e.Key != Key.Enter || Keyboard.Modifiers != ModifierKeys.Control) return;
            e.Handled = true;
            if (!e.IsRepeat) Translate(this, e);
        };
    }

    private void NavigateLibrary(KeyEventArgs e)
    {
        if (Keyboard.Modifiers == ModifierKeys.Control && e.Key == Key.F)
        {
            e.Handled = true;
            Query.Focus();
            Query.SelectAll();
            return;
        }
        if (Keyboard.Modifiers != ModifierKeys.None || e.IsRepeat) return;
        if (Query.IsKeyboardFocusWithin && e.Key == Key.Escape && Query.Text.Length > 0)
        {
            e.Handled = true;
            Query.Clear();
            return;
        }
        if (!Entries.IsEnabled || Entries.SelectedItem is not Favorite selected) return;
        if (Entries.IsKeyboardFocusWithin && e.Key == Key.Enter)
        {
            e.Handled = true;
            Detail.Focus();
        }
        else if ((Query.IsKeyboardFocusWithin && e.Key == Key.Down) ||
                 (Detail.IsKeyboardFocusWithin && e.Key == Key.Escape))
        {
            e.Handled = true;
            Entries.ScrollIntoView(selected);
            // Realize a virtualized row only on explicit navigation, never after a background refresh.
            if (Entries.ItemContainerGenerator.ContainerFromItem(selected) is null) Entries.UpdateLayout();
            if (Entries.ItemContainerGenerator.ContainerFromItem(selected) is ListBoxItem item) item.Focus();
        }
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        hotkey = new(this, () =>
        {
            var capture = work.Begin();
            Stop.IsEnabled = true;
            Status.Text = "正在读取选区…";
            return capture;
        }, text =>
        {
            Present();
            Source.Text = text;
            captured = new ReadingSource(text);
            Translate(this, new RoutedEventArgs());
        }, (message, present) =>
        {
            Stop.IsEnabled = false;
            if (present) Present();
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
        if (work.Busy) Status.Text = "已取消取词或分析。";
        work.Cancel();
        Stop.IsEnabled = false;
    }

    private void SourceChanged(object sender, TextChangedEventArgs e)
    {
        InvalidateWork();
        Output.Clear();
        captured = null;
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
        var source = captured ?? new ReadingSource(Source.Text);
        if (!source.MatchesDisplay(Source.Text))
        {
            Status.Text = "无法完整显示原文，已停止发送。请重新选取或手动输入。";
            return;
        }
        using var request = work.Begin();
        Stop.IsEnabled = true;
        Status.Text = "正在分析…";
        Analysis answer;
        try
        {
            answer = await client.AnalyzeAsync(Endpoint.Text.Trim(), Model.Text.Trim(),
                KeyBox.Password, source.Text, request.Token);
        }
        catch (Exception error)
        {
            if (!request.TryFinish()) return;
            Stop.IsEnabled = false;
            Status.Text = error is InvalidOperationException ? error.Message : "分析失败，请检查服务设置。";
            return;
        }

        if (!request.TryFinish()) return;
        Stop.IsEnabled = false;
        result = (source, answer);
        Output.Text = Format(answer);
        Save.IsEnabled = true;
        Status.Text = "分析完成，可收藏本次结果。";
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
        if (result is { } saved && saved.Source.MatchesDisplay(Source.Text) &&
            WriteRows(() => favorites.Add(saved.Source.Text, saved.Answer)))
        {
            Save.IsEnabled = false;
            Status.Text = "已保存到本机收藏。";
        }
    }

    private bool CanDelete => Library.IsSelected && !libraryFailed && !loader.Busy && !search.Busy &&
                              Entries.SelectedItem is Favorite;

    private void RemoveFavorite(object sender, RoutedEventArgs e)
    {
        if (CanDelete && Entries.SelectedItem is Favorite item &&
            MessageBox.Show(this, "删除选中的收藏？", "我的收藏", MessageBoxButton.YesNo,
                MessageBoxImage.Question, MessageBoxResult.No) == MessageBoxResult.Yes &&
            CanDelete && ReferenceEquals(Entries.SelectedItem, item))
            WriteRows(() => favorites.Remove(item));
    }

    private async void ExportBackup(object sender, RoutedEventArgs e)
    {
        if (!CanBackup) return;
        var dialog = new Microsoft.Win32.SaveFileDialog
        {
            Title = "备份全部收藏（明文，请使用新文件名）",
            FileName = $"SelectEnglish-{DateTime.Now:yyyyMMdd-HHmmss}.json",
            Filter = "JSON 备份 (*.json)|*.json", DefaultExt = ".json", OverwritePrompt = false
        };
        if (dialog.ShowDialog(this) != true || !CanBackup) return;
        string path = dialog.FileName;
        backingUp = true;
        Backup.IsEnabled = false;
        BackupStatus.Visibility = Visibility.Visible;
        BackupStatus.Text = "正在备份全部收藏…";
        try
        {
            int count = await Task.Run(() => favorites.ExportBackup(path));
            BackupStatus.Text = $"已备份全部 {count} 条收藏。请妥善保管明文文件。";
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException
                                      or InvalidDataException or ArgumentException or NotSupportedException)
        {
            BackupStatus.Text = "备份失败。请重新读取收藏，并选择可写位置及未使用的 JSON 文件名。";
        }
        finally
        {
            backingUp = false;
            Backup.IsEnabled = CanBackup;
        }
    }

    private bool CanBackup => !libraryFailed && !loader.Busy && !backingUp && rows.Length > 0;

    private async void Reload(object sender, RoutedEventArgs e)
    {
        search.Cancel();
        Entries.IsEnabled = DeleteEntry.IsEnabled = Backup.IsEnabled = false;
        SearchStatus.Text = "正在读取收藏…";
        await loader.ReloadAsync(ApplyRows);
    }

    private bool WriteRows(Func<Favorite[]> write)
    {
        loader.Cancel();
        Favorite[]? updated;
        try { updated = write(); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException or InvalidDataException)
        {
            updated = null;
        }
        ApplyRows(updated);
        return updated != null;
    }

    private void ApplyRows(Favorite[]? snapshot)
    {
        libraryFailed = snapshot is null;
        if (snapshot != null)
        {
            rows = snapshot;
            LibraryWarning.Visibility = Visibility.Collapsed;
        }
        else
        {
            LibraryWarning.Text = rows.Length == 0
                ? "无法读取最新收藏。请检查文件和访问权限，再点“重新读取”。"
                : "操作失败。当前显示上次读取的收藏，可能已过期。请重新读取。";
            LibraryWarning.Visibility = Visibility.Visible;
            if (!Library.IsSelected) Status.Text = "收藏文件正忙、损坏或已变化。请检查文件后重新读取。";
        }
        Filter(this, null);
    }

    private async void Filter(object sender, TextChangedEventArgs? e)
    {
        if (!Library.IsSelected || loader.Busy) return;
        Backup.IsEnabled = CanBackup;
        var selected = (Entries.SelectedItem as Favorite)?.Id;
        Entries.IsEnabled = DeleteEntry.IsEnabled = false;
        SearchStatus.Text = "正在筛选…";
        var matches = await search.FindAsync(rows, Query.Text, typing: e != null);
        if (matches is null) return;
        Entries.ItemsSource = matches;
        Entries.SelectedItem = FavoriteSearch.Select(matches, selected);
        Entries.IsEnabled = true;
        if (Entries.SelectedItem is Favorite current) Entries.ScrollIntoView(current);
        DeleteEntry.IsEnabled = CanDelete;
        if (matches.Length == 0) Detail.Text = rows.Length != 0 ? "没有匹配项。"
            : libraryFailed ? "收藏暂时不可用。" : "还没有收藏。";
        SearchStatus.Text = libraryFailed && rows.Length == 0 ? "无法读取收藏"
            : $"找到 {matches.Length} 条，共 {rows.Length} 条收藏。";
    }

    private void SelectFavorite(object sender, SelectionChangedEventArgs e)
    {
        DeleteEntry.IsEnabled = CanDelete;
        Detail.Text = Entries.SelectedItem is Favorite item ? item.Source + "\n\n" + Format(item.Result) : "";
    }

    protected override void OnClosed(EventArgs e)
    {
        InvalidateWork();
        loader.Cancel();
        search.Cancel();
        hotkey?.Dispose();
        client.Dispose();
        base.OnClosed(e);
    }
}
