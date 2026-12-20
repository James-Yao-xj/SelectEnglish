using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;

namespace SelectEnglish;

// Presentation only. Saving and searching always use the complete original model.
internal sealed class LearningPane
{
    private const string ExampleLabel = "离线示例  /  预设讲解";
    private readonly WrapPanel picker;
    private readonly RadioButton all;
    private readonly RadioButton vocabulary;
    private readonly RadioButton expressions;
    private readonly TextBox output;
    private readonly string outputName;
    private Analysis? answer;
    private string? source;
    private bool example;

    public LearningPane(WrapPanel picker, TextBox output)
    {
        this.picker = picker;
        this.output = output;
        outputName = AutomationProperties.GetName(output);
        picker.Visibility = Visibility.Collapsed;
        all = Add(LearningSection.All, "全部");
        Add(LearningSection.Translation, "译文");
        vocabulary = Add(LearningSection.Vocabulary, "生词");
        Add(LearningSection.Explanation, "整句解释");
        expressions = Add(LearningSection.Expressions, "固定表达");
    }

    private RadioButton Add(LearningSection section, string label)
    {
        var button = new RadioButton { Content = label };
        button.SetResourceReference(FrameworkElement.StyleProperty, "SectionLink");
        button.Checked += (_, _) => Render(section, button);
        picker.Children.Add(button);
        return button;
    }

    public void Clear(string message = "")
    {
        answer = null;
        source = null;
        picker.Visibility = Visibility.Collapsed;
        AutomationProperties.SetName(output, outputName);
        output.Text = message;
    }

    public void Show(Analysis value, string? original = null, bool isExample = false)
    {
        answer = value;
        source = original;
        example = isExample;
        var labels = LearningText.StudyLabels(value);
        SetLabel(vocabulary, labels.Vocabulary);
        SetLabel(expressions, labels.Expressions);
        picker.Visibility = Visibility.Visible;
        if (all.IsChecked == true) Render(LearningSection.All, all);
        else all.IsChecked = true;
    }

    private static void SetLabel(RadioButton button, string label)
    {
        button.Content = label;
        AutomationProperties.SetName(button, label);
    }

    private void Render(LearningSection selected, RadioButton button)
    {
        if (answer == null) return;
        var context = example ? outputName + "，离线示例" : outputName;
        AutomationProperties.SetName(output, $"{context}，{button.Content}");
        if (selected == LearningSection.All)
            output.Text = LearningText.Format(answer, example ? ExampleLabel : source);
        else
        {
            var section = LearningText.Section(answer, selected);
            output.Text = example ? ExampleLabel + "\n\n" + section : section;
        }
        output.Select(0, 0);
        output.ScrollToHome();
    }
}
