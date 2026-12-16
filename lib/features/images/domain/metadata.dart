/// Information a file carries besides its picture, grouped as the user sees
/// it. Removing metadata never changes the picture itself.
enum MetadataKind {
  /// GPS coordinates, place names or map georeferencing.
  location,

  /// Camera or phone make, model, lens, serial numbers and capture settings.
  device,

  /// When the photo was taken, digitized or edited.
  date,

  /// Author, copyright, titles, descriptions, keywords and comments.
  author,

  /// The app or computer that created or edited the file.
  software,

  /// Anything else, such as thumbnails, editing history or private blocks.
  other,
}
