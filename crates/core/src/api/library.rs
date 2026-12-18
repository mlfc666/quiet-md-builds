//! A library on disk: documents and folders (`store`), top-level folders, pins, what a folder shows,
//! where pictures and attachments go, history versions, who wrote what, the guides. Item by item.

pub use crate::doc_kind::DocKind;
pub use crate::store::{Entry, Store};

pub mod doc_stats { pub use crate::doc_stats::{char_count, created, doc_text, word_count}; }
pub mod guides { pub use crate::guides::{files, folder_name}; }
pub mod library_paths { pub use crate::library_paths::{ASSETS, FORMAT, INTERNAL, assets_in, file_name_for, flat_at}; }
pub mod pins { pub use crate::pins::{sorted, top_key}; }
pub mod shown { pub use crate::shown::{Survey, skips_dir, survey}; }
pub mod store { pub use crate::store::{Entry, InfoRow, Locked, PageWidth, Place, Store, TRASH_DAYS, TrashEntry}; }
pub mod top_folders { pub use crate::top_folders::{AddError, RenameError, TopFolder, TopFolderEntry, TopFolders}; }
pub mod versions { pub use crate::versions::{Version, clamp_limit}; }
pub mod writers { pub use crate::writers::parse; }
