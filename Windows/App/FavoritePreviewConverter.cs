using System.Globalization;
using System.Windows.Data;

namespace SelectEnglish;

public sealed class FavoritePreviewConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value switch
        {
            Favorite row => FavoritePreview.AccessibleName(row),
            DateTimeOffset saved => FavoritePreview.SavedTime(saved),
            string text => FavoritePreview.SingleLine(text),
            _ => string.Empty
        };

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
