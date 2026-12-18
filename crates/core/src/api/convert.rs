//! Converting documents: Markdown in and out, DocxXML (the file format), pasted text and HTML, and
//! imports from other apps (思源), item by item.

pub mod docxml { pub use crate::docxml::{serialize, to_inline}; }
pub mod markdown { pub use crate::markdown::{EXPORT_ASSETS, Loss, clipboard, export_to, front_matter, front_matter_times, losses, parse_file, wiki_images}; }
pub mod paste { pub use crate::paste::{Off, markdown_to_blocks, md_inline}; }
pub mod siyuan { pub use crate::siyuan::{DataTables, Labels, Ref, import, markdown_text, markdown_times, open, recognizes}; }
