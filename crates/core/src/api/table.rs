//! 数据表: the model, its SQLite files, views, queries, formulas, CSV. Item by item.

pub use crate::table::{Base, BaseOp, Cond, DateFmt, DateRef, Field, FieldId, FieldOpts, FieldType, Filter, FilterOp, NumberStyle, RecId, Rollup, SelectOption, SortBy, Stat, Table, TableId, TableRef, Value, View, ViewKind, block_markdown, sqlite_name_ok};
pub use crate::table::ops::{Dirty, Doc, Op};

pub mod csv { pub use crate::table::csv::{export, import, parse, to_markdown, write}; }
pub mod field { pub use crate::table::field::{default_opts, display_in, infer_type, iso, now, parse_date, parse_number, split_list, today}; }
pub mod formula { pub use crate::table::formula::{check, compile, deps}; }
pub mod ops { pub use crate::table::ops::{Dirty, Doc, Op}; }
pub mod query { pub use crate::table::query::{Row, ViewResult, ops_for, passes, run, stat, stats_for}; }
pub mod sample { pub use crate::table::sample::demo; }
pub mod sqlite { pub use crate::table::sqlite::{all_text, create, is_table_file, load, load_marked, replace_text, rewrite_notes, save, stamp}; }
pub mod wire { pub use crate::table::wire::{decode, encode}; }
