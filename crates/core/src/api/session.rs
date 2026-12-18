//! Editing a document: `editor::Core` takes every change to its structure (checkpoint, a Core
//! method, then changed), finding and replacing.

pub use crate::editor::core::{Core, Pos, Selection};

pub mod editor {
    pub mod core { pub use crate::editor::core::{Core, DropPlace, Pos, Selection}; }
    pub mod find { pub use crate::editor::find::replace_all; }
}
