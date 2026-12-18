//! The window's side of `releases` (its `impl Workspace`): moved here from src/releases.rs,
//! which keeps the feature's own types and logic.
use crate::releases::{PLACED, SHOWN, TOGGLED};
use gpui::prelude::FluentBuilder;
use gpui::*;
use crate::app::Workspace;
use crate::design::{color, Badge, Button, ButtonSize, Card, Pointer, Separator};
use crate::l10n::tr;
use crate::theme;
use crate::releases::{OVERDRAW, VERSION, all, blocked, next_shown, page_slice, place, previous, rich};

impl Workspace {
    /// 设置 › 更新日志: 回滚 (the two versions before this one) over the notes of every version.
    pub(crate) fn changelog_page(&self, cx: &mut Context<Self>) -> AnyElement {
        let releases = all();
        let library = self.store.library_format();
        let busy = crate::update::rollback_state(cx);
        let size = theme::ui_font();
        // 回滚: one way back, to the version before this one (the user, 2026-12-16: the list is only
        // the changelog, 「还是保留一个回滚」): its row above the list, the version and its date, the
        // button or why not; none when there is no earlier version; offered where an update is
        // (not the web, not iOS)
        let back: Vec<AnyElement> = if cfg!(any(target_family = "wasm", target_os = "ios")) { vec![] } else {
            previous(releases, VERSION).into_iter().map(|r| {
                let desc = match blocked(r.format, library) {
                    Some(why) => why.into(),
                    None => tr("文档、文件夹和设置都会保留。", "Your documents, folders and settings stay.").into(),
                };
                crate::settings::row(crate::localized_format!("Quiet {}（{}）", "Quiet {} ({})", r.version, r.date), Some(desc), self.rollback_control(r.version, r.format, library, &busy, cx)).into_any_element()
            }).collect()
        };
        let mut card = Card::new("changelog").w_full().overflow_hidden();
        let total = releases.len();
        let (n, has_more) = page_slice(total, SHOWN.with(|s| s.get()));
        // Only the releases in and near the view are built; the rest stand as their last measured
        // height (the page redraws every frame it scrolls, and laying out every version's notes made
        // it stutter). One not measured yet, or whose shape changed, is built and measured.
        let lang = crate::l10n::lang();
        let scroll = &self.settings_scroll;
        let (from, to) = { let top = -f32::from(scroll.offset().y); (top - OVERDRAW, top + f32::from(scroll.bounds().size.height) + OVERDRAW) };
        for (i, r) in releases[..n].iter().enumerate() {
            let v = r.version.to_string();
            let open = (i == 0) != TOGGLED.with(|t| t.borrow().contains(&v));
            let away = PLACED.with(|p| p.borrow().get(r.version).copied()).filter(|p| p.shape.open == open && p.shape.lang == lang && p.shape.size == size && (p.top + p.height < from || p.top > to));
            if let Some(p) = away {
                card = card.child(div().w_full().h(px(p.height)).relative().child(place(r.version, open, lang, size, true, scroll)));
                if i + 1 < n { card = card.child(Separator::new()); }
                continue;
            }
            let toggle = { let v = v.clone(); cx.listener(move |_, _: &ClickEvent, _, cx| { TOGGLED.with(|t| { let mut t = t.borrow_mut(); if !t.remove(&v) { t.insert(v.clone()); } }); cx.notify() }) };
            let head = div().id(SharedString::from(format!("release-{v}"))).w_full().flex().items_center().gap(px(8.)).cursor_control().on_click(toggle)
                .child(crate::ui::icon(if open { "chevron-down" } else { "chevron-right" }, 14., color::muted_foreground()))
                .child(div().text_size(px(size + 1.)).line_height(px(size + 7.)).font_weight(FontWeight::SEMIBOLD).text_color(color::foreground()).child(v.clone()))
                .when(!r.date.is_empty(), |d| d.child(div().text_size(px(size)).text_color(color::muted_foreground()).child(r.date)))
                .when(r.version == VERSION, |d| d.child(Badge::outline(tr("当前版本", "Current")).text_color(color::muted_foreground())));
            let body = open.then(|| {
                div().pl(px(22.)).pt(px(8.)).flex().flex_col().gap(px(6.)).text_size(px(size)).line_height(px(size + 8.)).text_color(color::foreground())
                    .children(r.intro.iter().map(|p| div().text_color(color::muted_foreground()).child(rich(p))))
                    .children(r.items.iter().map(|it| div().flex().flex_col().gap(px(4.))
                        .child(div().flex().gap(px(8.)).child(div().flex_none().text_color(color::muted_foreground()).child("•")).child(div().flex_1().min_w_0().child(rich(it.text))))
                        .children(it.sub.iter().map(|s| div().pl(px(16.)).flex().gap(px(8.)).child(div().flex_none().text_color(color::muted_foreground()).child("–")).child(div().flex_1().min_w_0().text_color(color::muted_foreground()).child(rich(s)))))))
                    .children(r.outro.iter().map(|p| div().text_color(color::muted_foreground()).child(rich(p))))
            });
            card = card.child(div().w_full().px(px(16.)).py(px(12.)).flex().flex_col().relative().child(head).children(body).child(place(r.version, open, lang, size, false, scroll)));
            if i + 1 < n { card = card.child(Separator::new()); }
        }
        let g = crate::design::geo();
        div().w_full().flex().flex_col().gap(px(g.section_gap))
            .when(!back.is_empty(), |d| d.child(crate::settings::group("group-rollback", Some(tr("回到上一版", "Previous version")), back)
                .when_some(busy.error.clone(), |d, e| d.child(div().px(px(4.)).text_size(px(theme::ui_font_small())).text_color(color::destructive()).child(e)))))
            .child(div().w_full().flex().flex_col().gap(px(g.label_gap))
                .child(crate::settings::caption(tr("所有版本", "All versions")))
                .child(card)
                .when(has_more, |d| d.child(div().w_full().pt(px(4.)).flex().justify_center()
                    .child(Button::outline("changelog-older").sized(ButtonSize::Sm).label(tr("更早的版本", "Older versions"))
                        .relative().children(crate::devtools::anchor_probe("changelog-older"))
                        .on_click(cx.listener(move |_, _, _, cx| {
                            SHOWN.with(|s| s.set(next_shown(s.get(), total)));
                            cx.notify();
                        }))))))
            .into_any_element()
    }

    /// 回滚 for `version`: the button, its progress while the package comes down, off when the
    /// version can't open this library; a copy that can't replace itself gets the version's page.
    fn rollback_control(&self, version: &'static str, format: u32, library: u32, busy: &crate::update::RollbackState, cx: &mut Context<Self>) -> AnyElement {
        let id = SharedString::from(format!("rollback-{version}"));
        if busy.version.as_deref() == Some(version) {
            return div().text_size(px(theme::ui_font_small())).text_color(color::muted_foreground())
                .child(crate::localized_format!("正在下载 {}…", "Downloading {}…", version)).into_any_element();
        }
        if !crate::update::can_replace_itself() {
            let url = format!("https://github.com/s1dashu/quiet-md/releases/tag/v{version}");
            return Button::outline(id).sized(ButtonSize::Sm).label(crate::localized_format!("下载上一版（{}）", "Download {}", version))
                .on_click(move |_, _, cx| { crate::editor::open_link(cx, &url); }).into_any_element();
        }
        let off = blocked(format, library).is_some() || busy.version.is_some();
        Button::outline(id.clone()).sized(ButtonSize::Sm).label(crate::localized_format!("回到上一版（{}）", "Go back to {}", version)).disabled(off)
            .relative().children(crate::devtools::anchor_probe(id))
            .when(!off, |b| b.on_click(cx.listener(move |w, _, _, cx| { w.confirm = Some(crate::app::Confirm::Rollback(version.to_string())); cx.notify() })))
            .into_any_element()
    }
}
