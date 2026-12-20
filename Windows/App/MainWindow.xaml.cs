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
    private ReadingSource? displayedSource;
    private readonly LearningPane readingPane;
    private readonly LearningPane detailPane;
    private Favorite? displayedFavorite;
    private bool rebinding;
    private readonly FavoriteWriter writer = new();
    private readonly FavoriteLoader loader;
    private readonly FavoriteSearch search = new();
    private Favorite[] rows = [];
    private bool libraryFailed;
    private bool backingUp;

    public MainWindow()
    {
        loader = new FavoriteLoader(favorites.ReadAsync);
        InitializeComponent();
        UpdateSourceLength();
        readingPane = new LearningPane(ReadingSection, Output);
        detailPane = new LearningPane(DetailSection, Detail, includeOriginal: true);
        Model.TextChanged += (_, _) => SetupChanged();
        KeyBox.PasswordChanged += (_, _) => SetupChanged();
        Tabs.SelectionChanged += (sender, e) =>
        {
            if (e.OriginalSource != Tabs) return;
            if (Library.IsSelected) Reload(sender, e);
            else
            {
                loader.Cancel();
                CancelSearch();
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
            if (e.Key == Key.OemComma && Keyboard.Modifiers == ModifierKeys.Control)
            {
                e.Handled = true;
                if (!e.IsRepeat)
                {
                    Settings.IsSelected = true;
                    if (CheckSettings())
                    {
                        Endpoint.Focus();
                        Endpoint.BringIntoView();
                    }
                }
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
        if (Detail.IsKeyboardFocusWithin && e.Key == Key.F8 &&
            Keyboard.Modifiers is ModifierKeys.None or ModifierKeys.Shift)
        {
            e.Handled = true;
            if (!e.IsRepeat) MoveFavorite(forward: Keyboard.Modifiers == ModifierKeys.None);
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
        if (Detail.IsKeyboardFocusWithin && e.Key == Key.F3 && !rebinding &&
            ReferenceEquals(displayedFavorite, selected) &&
            search.MatchHint(Entries.ItemsSource as Favorite[], Entries.SelectedIndex, selected) is { } hint)
        {
            e.Handled = true;
            detailPane.OpenMatch(hint.Section);
            return;
        }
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
        hotkey = new(this, work, () =>
        {
            UpdateReadingControls();
            Status.Text = "正在读取选区…";
        }, text =>
        {
            Present();
            ClearAnswer();
            Source.Text = text;
            captured = new ReadingSource(text);
            UpdateSourceLength();
            Translate(this, new RoutedEventArgs());
        }, (message, present) =>
        {
            UpdateReadingControls();
            if (present) Present();
            Status.Text = message;
        });
        RegisterShortcut();
    }

    private void RetryHotkey(object sender, RoutedEventArgs e) => RegisterShortcut();

    private void RegisterShortcut()
    {
        if (hotkey == null) return;
        bool registered = hotkey.TryRegister();
        Shortcut.Text = registered ? "选中英文后按 Ctrl+Alt+T 自动分析"
            : RetryShortcut.Visibility == Visibility.Visible
                ? "Ctrl+Alt+T 仍不可用，请检查占用或手动输入"
                : "Ctrl+Alt+T 不可用，请检查快捷键占用";
        RetryShortcut.Visibility = registered ? Visibility.Collapsed : Visibility.Visible;
    }

    private void Present()
    {
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Tabs.SelectedIndex = 0;
        Activate();
    }

    private void UpdateReadingControls()
    {
        Stop.IsEnabled = work.Busy;
        LibraryEscapeHint.Text = work.Busy ? "Esc 取消取词或分析" : "Esc 返回列表或清空搜索";
        SubmitTranslation.IsEnabled = !work.Translating;
    }

    private void InvalidateWork(string? idleMessage = null)
    {
        if (work.Busy) Status.Text = "已取消取词或分析。";
        else if (idleMessage != null) Status.Text = idleMessage;
        work.Cancel();
        UpdateReadingControls();
    }

    private ReadingSource CurrentSource => captured ?? new ReadingSource(Source.Text);

    private void UpdateSourceLength() => SourceLength.Text = CurrentSource.LengthHint();

    private void SourceChanged(object sender, TextChangedEventArgs e)
    {
        InvalidateWork("输入英文后按 Ctrl+Enter 翻译。");
        captured = null;
        UpdateSourceLength();
        ClearAnswer();
    }

    private void ClearAnswer()
    {
        displayedSource = null;
        readingPane.Clear();
        writer.Current = null;
        DismissWriteSuccess();
        Save.IsEnabled = false;
    }

    private void SetupChanged()
    {
        InvalidateWork("服务设置已更改，请重新检查格式。");
        SetupFeedback.Visibility = Visibility.Collapsed;
        SetupFeedback.Text = string.Empty;
    }

    private void EndpointChanged(object sender, TextChangedEventArgs e)
    {
        SetupChanged();
        KeyBox.Clear();
    }

    private void Example(object sender, RoutedEventArgs e)
    {
        var demo = ReadingExample.ForEmptyEditor(Source.Text, work.Busy);
        if (demo is null) return;
        Source.Text = ReadingExample.Sentence;
        readingPane.Show(demo, isExample: true);
        Status.Text = "试读未联网。点击翻译或按 Ctrl+Enter 会发送例句并可能产生费用。";
    }

    private void Cancel(object sender, RoutedEventArgs e) => InvalidateWork();

    private bool CheckSettings()
    {
        var issue = ServiceSetup.Check(Endpoint.Text.Trim(), Model.Text.Trim(), KeyBox.Password, out _);
        if (issue != null)
        {
            SetupFeedback.Text = issue.Message;
            SetupFeedback.Visibility = Visibility.Visible;
            Control field = issue.Field switch
            {
                SetupField.Endpoint => Endpoint,
                SetupField.Model => Model,
                _ => KeyBox
            };
            field.Focus();
            field.BringIntoView();
            return false;
        }
        SetupFeedback.Visibility = Visibility.Collapsed;
        return true;
    }

    private void ReturnToReading(object sender, RoutedEventArgs e)
    {
        if (!CheckSettings()) return;
        Tabs.SelectedIndex = 0;
        Source.Focus();
        if (!work.Busy) Status.Text = "格式检查通过，尚未验证服务。按 Ctrl+Enter 翻译。";
    }

    private async void Translate(object sender, RoutedEventArgs e)
    {
        using var request = work.TryBeginTranslation();
        if (request == null) return;
        var source = CurrentSource;
        var problem = ReadingSource.InputProblem(source.Text);
        if (problem != null || !source.MatchesDisplay(Source.Text, displayedSource, out bool retry))
        {
            if (!request.TryFinish()) return;
            ClearAnswer();
            UpdateReadingControls();
            Status.Text = problem ?? "无法完整显示原文，已停止发送。请重新选取或手动输入。";
            return;
        }
        if (!retry) ClearAnswer();
        UpdateReadingControls();
        Status.Text = retry ? "正在重新分析，当前显示上次结果。" : "正在分析…";
        Analysis answer;
        try
        {
            answer = await client.AnalyzeAsync(Endpoint.Text.Trim(), Model.Text.Trim(),
                KeyBox.Password, source.Text, request.Token);
        }
        catch (Exception error)
        {
            if (!request.TryFinish()) return;
            UpdateReadingControls();
            var message = AnalysisClient.FailureMessage(error);
            Status.Text = retry ? message + " 已保留上次结果。" : message;
            return;
        }

        if (!request.TryFinish()) return;
        UpdateReadingControls();
        displayedSource = source;
        writer.Current = new(source, answer);
        DismissWriteSuccess();
        readingPane.Show(answer);
        Save.IsEnabled = writer.CanSave;
        Status.Text = "分析完成。";
    }

    private async void SaveFavorite(object sender, RoutedEventArgs e)
    {
        if (writer.CanSave && writer.Current is { } saved && saved.Source.MatchesDisplay(Source.Text))
            await WriteRowsAsync(() => favorites.Add(saved.Source.Text, saved.Answer), saved);
    }

    private bool CanDelete => Library.IsSelected && !writer.Busy && !libraryFailed && !loader.Busy && !search.Busy &&
                              Entries.SelectedItem is Favorite;

    private async void RemoveFavorite(object sender, RoutedEventArgs e)
    {
        if (CanDelete && Entries.SelectedItem is Favorite item &&
            MessageBox.Show(this, FavoritePreview.DeletePrompt(item), "删除收藏", MessageBoxButton.YesNo,
                MessageBoxImage.Question, MessageBoxResult.No) == MessageBoxResult.Yes &&
            CanDelete && ReferenceEquals(Entries.SelectedItem, item))
        {
            var neighbors = Entries.ItemsSource is Favorite[] visible
                ? FavoriteSearch.Around(visible, Entries.SelectedIndex, item) : default;
            await WriteRowsAsync(() => favorites.Remove(item), null, neighbors);
        }
    }

    private async void ExportBackup(object sender, RoutedEventArgs e)
    {
        if (!CanBackup) return;
        var dialog = new Microsoft.Win32.SaveFileDialog
        {
            Title = "备份全部收藏（明文，请使用新文件名）",
            FileName = Favorites.SuggestedBackupName(DateTime.Now),
            AddToRecent = false,
            CreateTestFile = false, // Validate the chosen leaf before any attempt to write.
            Filter = "JSON 备份 (*.json)|*.json", DefaultExt = ".json", OverwritePrompt = false
        };
        // WPF activates the shell dialog inside ShowDialog, before any file work.
        try
        {
            if (dialog.ShowDialog(this) != true) return;
        }
        catch (Exception error) when (error is System.Runtime.InteropServices.COMException
                                      or System.ComponentModel.Win32Exception or UnauthorizedAccessException)
        {
            BackupStatus.Text = "无法打开或使用保存窗口。请稍后重试，备份尚未开始。";
            BackupStatus.Visibility = Visibility.Visible;
            return;
        }
        if (!CanBackup) return;
        string path = dialog.FileName;
        BackupStatus.Visibility = Visibility.Visible;
        if (Favorites.BackupPathProblem(path) is { } issue)
        {
            BackupStatus.Text = issue;
            return;
        }
        backingUp = true;
        Backup.IsEnabled = false;
        BackupStatus.Text = "正在备份全部收藏…";
        try
        {
            int count = await Task.Run(() => favorites.ExportBackup(path));
            BackupStatus.Text = $"上次备份写入 {count} 条收藏。若期间有更改，请重新备份。请妥善保管明文文件。";
        }
        catch (Exception error) when (error is BackupDestinationExistsException or BackupWriteException)
        {
            BackupStatus.Text = error.Message;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or JsonException
                                      or InvalidDataException or ArgumentException or NotSupportedException)
        {
            BackupStatus.Text = "备份失败。请重新读取收藏，确认有可用的记录后再试。";
        }
        finally
        {
            backingUp = false;
            if (!writer.Busy) CloseNotice.Visibility = Visibility.Collapsed;
            Backup.IsEnabled = CanBackup;
        }
    }

    private bool CanBackup => !writer.Busy && !libraryFailed && !loader.Busy && !backingUp && rows.Length > 0;

    private void CancelSearch()
    {
        search.Cancel();
        detailPane.MarkMatch(null);
    }

    private async void Reload(object sender, RoutedEventArgs e)
    {
        if (writer.Busy) return;
        CancelSearch();
        Entries.IsEnabled = DeleteEntry.IsEnabled = Backup.IsEnabled = false;
        SearchStatus.Text = "正在读取收藏…";
        await loader.ReloadAsync(snapshot =>
        {
            if (snapshot != null) DismissWriteSuccess();
            ApplyRows(snapshot, default);
        });
    }

    private void DismissWriteSuccess()
    {
        if (!writer.Busy && writer.SuccessMessage != null)
            StorageStatus.Visibility = Visibility.Collapsed;
    }

    private async Task WriteRowsAsync(Func<Favorite[]> write, FavoriteWriter.Candidate? saving,
                                      FavoriteSearch.Neighbors neighbors = default)
    {
        var deletionQuery = saving == null ? Query.Text : null;
        loader.Cancel();
        CancelSearch();
        Save.IsEnabled = Entries.IsEnabled = DeleteEntry.IsEnabled = false;
        RefreshLibrary.IsEnabled = Backup.IsEnabled = false;
        StorageStatus.Visibility = Visibility.Visible;
        StorageStatus.Text = saving != null ? "正在保存收藏…" : "正在删除收藏…";
        SearchStatus.Text = "正在更新收藏…";
        await writer.WriteAsync(write, saving, updated =>
        {
            if (!backingUp) CloseNotice.Visibility = Visibility.Collapsed;
            RefreshLibrary.IsEnabled = true;
            Save.IsEnabled = writer.CanSave;
            StorageStatus.Text = writer.SuccessMessage ?? (saving != null
                ? "上次收藏失败。请检查文件或稍后重试。"
                : "上次删除失败。请重新读取收藏后重试。");
            ApplyRows(updated, updated != null && deletionQuery == Query.Text ? neighbors : default);
        });
    }

    private void ApplyRows(Favorite[]? snapshot, FavoriteSearch.Neighbors neighbors)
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
        }
        RefreshMatches(false, neighbors);
    }

    private void ClearFilter(object sender, RoutedEventArgs e)
    {
        Query.Focus();
        Query.Clear();
    }

    private void Filter(object sender, TextChangedEventArgs e)
    {
        ClearQuery.IsEnabled = Query.Text.Length > 0;
        RefreshMatches(true, default);
    }

    private async void RefreshMatches(bool typing, FavoriteSearch.Neighbors neighbors)
    {
        if (!Library.IsSelected || loader.Busy || writer.Busy) return;
        Backup.IsEnabled = CanBackup;
        var selected = (Entries.SelectedItem as Favorite)?.Id;
        Entries.IsEnabled = DeleteEntry.IsEnabled = false;
        detailPane.MarkMatch(null);
        SearchStatus.Text = "正在筛选…";
        await search.FindAsync(rows, Query.Text, typing, matches => BindMatches(matches, selected, neighbors));
    }

    private void BindMatches(Favorite[] matches, Guid? selected, FavoriteSearch.Neighbors neighbors)
    {
        rebinding = true;
        try
        {
            Entries.ItemsSource = matches;
            Entries.SelectedItem = search.RestoreSelection(matches, selected, rows.Length > 0, neighbors);
        }
        finally { rebinding = false; }
        Entries.IsEnabled = true;
        if (Entries.SelectedItem is Favorite current) Entries.ScrollIntoView(current);
        UpdateDetail();
        if (matches.Length == 0) detailPane.Clear(rows.Length != 0 ? "没有匹配项。"
            : libraryFailed ? "收藏暂时不可用。" : "还没有收藏。");
    }

    private void PreviousFavorite(object sender, RoutedEventArgs e) => MoveFavorite(forward: false);
    private void NextFavorite(object sender, RoutedEventArgs e) => MoveFavorite(forward: true);

    private void MoveFavorite(bool forward)
    {
        if (!Library.IsSelected || !Entries.IsEnabled || rebinding ||
            Entries.ItemsSource is not Favorite[] visible || Entries.SelectedItem is not Favorite selected) return;
        if (FavoriteSearch.MoveDetail(visible, Entries.SelectedIndex, selected, forward,
                                      detailPane.CurrentSection, KeepSection.IsChecked == true) is not { } move) return;
        // Suppress the ordinary list-click render so All never flashes before the requested section.
        rebinding = true;
        try { Entries.SelectedItem = move.Target; }
        finally { rebinding = false; }
        UpdateDetail(move);
        Entries.ScrollIntoView(move.Target);
    }

    private void SelectFavorite(object sender, SelectionChangedEventArgs e)
    {
        if (!rebinding) UpdateDetail();
    }

    private void UpdateDetail(FavoriteSearch.DetailMove? move = null)
    {
        DeleteEntry.IsEnabled = CanDelete;
        var item = Entries.SelectedItem as Favorite;
        int index = Entries.SelectedIndex;
        int count = Entries.Items.Count;
        PreviousEntry.IsEnabled = index > 0;
        NextEntry.IsEnabled = index >= 0 && index + 1 < count;
        if (Entries.IsEnabled)
        {
            string position = index >= 0 ? $"当前第 {index + 1} 条，" : "";
            var hint = search.MatchHint(Entries.ItemsSource as Favorite[], index, item);
            detailPane.MarkMatch(hint?.Section);
            if (hint is { } match) position += match.Label + "，";
            SearchStatus.Text = libraryFailed && rows.Length == 0 ? "无法读取收藏"
                : $"{position}找到 {count} 条，共 {rows.Length} 条收藏。";
        }
        if (ReferenceEquals(displayedFavorite, item)) return;
        displayedFavorite = item;
        if (item == null) detailPane.Clear();
        else detailPane.Show(item.Result, item.Source, initial: move?.SectionFor(item) ?? LearningSection.All);
    }

    protected override void OnClosing(System.ComponentModel.CancelEventArgs e)
    {
        base.OnClosing(e);
        if (!writer.Busy && !backingUp) return;
        e.Cancel = true;
        CloseNotice.Visibility = Visibility.Visible;
    }

    protected override void OnClosed(EventArgs e)
    {
        InvalidateWork();
        loader.Cancel();
        CancelSearch();
        hotkey?.Dispose();
        client.Dispose();
        base.OnClosed(e);
    }
}
