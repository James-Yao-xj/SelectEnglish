using System.Globalization;
using System.Windows.Data;

namespace SelectEnglish;

public sealed class FavoritePreviewConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is string text ? FavoritePreview.SingleLine(text) : string.Empty;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
