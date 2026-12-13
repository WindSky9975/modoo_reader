/// Progress through a book, in `0..1`.
///
/// Computed from character offsets rather than from page counts. Page counts
/// cannot express both ends of a book: the first page has to read 0% and the
/// last page 100%, but `pageIndex / pageCount` starts at 0 and stops one step
/// short of 1 — and a chapter laid out as a single page divides by one
/// (DEVELOPMENT_PLAN §3.5.1 makes offsets the source of truth for exactly this
/// reason).
///
/// [absoluteOffset] is where the reader has reached: the first character of the
/// current page, or the end of the book when that page is the last one.
/// [bookLength] is the length of the whole book.
double bookProgress({required int absoluteOffset, required int bookLength}) {
  if (bookLength <= 0) return 0;
  return (absoluteOffset / bookLength).clamp(0.0, 1.0);
}
