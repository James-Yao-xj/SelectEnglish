using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;

namespace SelectEnglish;

// Presentation only. Saving and searching always use the complete original model.
internal sealed class LearningPane
{
    private const string ExampleLabel = "离线示例  /  预设讲解";
    private readonly WrapPanel picker;
    private readonly Dictionary<LearningSection, RadioButton> links = new();
    private RadioButton? marked;
    private readonly TextBox output;
    private readonly string outputName;
    private Analysis? answer;
    private string? source;
    private bool example;
    public LearningSection CurrentSection { get; private set; }

    public LearningPane(WrapPanel picker, TextBox output, bool includeOriginal = false)
    {
        this.picker = picker;
        this.output = output;
        outputName = AutomationProperties.GetName(output);
        picker.Visibility = Visibility.Collapsed;
        Add(LearningSection.All, "全部");
        if (includeOriginal) Add(LearningSection.Original, "原文");
        Add(LearningSection.Translation, "译文");
        Add(LearningSection.Vocabulary, "生词");
        Add(LearningSection.Explanation, "整句解释");
        Add(LearningSection.Expressions, "固定表达");
    }

    private void Add(LearningSection section, string label)
    {
        var button = new RadioButton { Content = label };
        button.SetResourceReference(FrameworkElement.StyleProperty, "SectionLink");
        button.Checked += (_, _) => Render(section, button);
        picker.Children.Add(button);
        links.Add(section, button);
    }

    public void MarkMatch(LearningSection? section)
    {
        var next = section is { } key ? links.GetValueOrDefault(key) : null;
        if (next == marked) return;
        if (marked != null)
        {
            marked.Tag = null;
            AutomationProperties.SetItemStatus(marked, string.Empty);
        }
        marked = next;
        if (marked != null)
        {
            marked.Tag = "SearchMatch";
            AutomationProperties.SetItemStatus(marked, "搜索匹配");
        }
    }

    public void OpenMatch(LearningSection section)
    {
        // Use the normal Checked handler without moving focus or resetting an open section.
        if (answer != null && marked != null && marked == links[section] && marked.IsChecked != true)
            marked.IsChecked = true;
    }

    public void Clear(string message = "")
    {
        MarkMatch(null);
        CurrentSection = LearningSection.All;
        answer = null;
        source = null;
        picker.Visibility = Visibility.Collapsed;
        AutomationProperties.SetName(output, outputName);
        output.Text = message;
    }

    public void Show(Analysis value, string? original = null, bool isExample = false,
                     LearningSection initial = LearningSection.All)
    {
        answer = value;
        source = original;
        example = isExample;
        var labels = LearningText.StudyLabels(value);
        SetLabel(links[LearningSection.Vocabulary], labels.Vocabulary);
        SetLabel(links[LearningSection.Expressions], labels.Expressions);
        picker.Visibility = Visibility.Visible;
        var button = links[initial];
        if (button.IsChecked == true) Render(initial, button);
        else button.IsChecked = true;
    }

    private static void SetLabel(RadioButton button, string label)
    {
        button.Content = label;
        AutomationProperties.SetName(button, label);
    }

    private void Render(LearningSection selected, RadioButton button)
    {
        if (answer == null) return;
        CurrentSection = selected;
        var context = example ? outputName + "，离线示例" : outputName;
        AutomationProperties.SetName(output, $"{context}，{button.Content}");
        var section = LearningText.Section(answer, selected, source);
        output.Text = example ? ExampleLabel + "\n\n" + section : section;
        output.Select(0, 0);
        output.ScrollToHome();
    }
}
