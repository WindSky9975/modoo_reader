/// Progress through a book, in `0..1`.
///
/// Computed from character offsets rather than from page counts. Page counts
/// cannot express "the end" reliably: a chapter with a single page would divide
/// by one, the last chapter of a two chapter book would still report 50%, and
/// nothing would ever reach 100% (DEVELOPMENT_PLAN §3.5.1 makes offsets the
/// source of truth for exactly this reason).
///
/// [absoluteOffset] is the exclusive end of what the reader can see: the last
/// character of the current page. [bookLength] is the length of the whole book.
double bookProgress({required int absoluteOffset, required int bookLength}) {
  if (bookLength <= 0) return 0;
  return (absoluteOffset / bookLength).clamp(0.0, 1.0);
}
