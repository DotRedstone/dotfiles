# ---
# Module: Camoufox GUI Manager
# Description: Desktop GUI for managing isolated Camoufox accounts, proxies, and fingerprints
# Scope: Home Manager
# ---

{ pkgs, common, launcher }:
let
  pythonGui = pkgs.python3.withPackages (ps: [
    ps.pyqt6
    ps.browserforge
  ]);

  guiScript = pkgs.writeScriptBin "camoufox-manager" ''
    #!${pythonGui}/bin/python3
    import argparse
    import importlib.util
    import json
    import shutil
    import subprocess
    import sys

    from PyQt6.QtWidgets import (
        QApplication,
        QCheckBox,
        QComboBox,
        QDialog,
        QDialogButtonBox,
        QFormLayout,
        QHBoxLayout,
        QHeaderView,
        QLabel,
        QLineEdit,
        QMainWindow,
        QMessageBox,
        QPushButton,
        QTableWidget,
        QTableWidgetItem,
        QVBoxLayout,
        QWidget,
    )

    spec = importlib.util.spec_from_file_location("camoufox_common", "${common}")
    cc = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cc)

    LAUNCHER_BIN = "${launcher}/bin/camoufox-profile"

    PRESETS = [
        ("美国西部 (Los Angeles / en-US)", "America/Los_Angeles", "en-US"),
        ("美国东部 (New York / en-US)", "America/New_York", "en-US"),
        ("日本 (Tokyo / ja-JP)", "Asia/Tokyo", "ja-JP"),
        ("新加坡 (Singapore / en-SG)", "Asia/Singapore", "en-SG"),
        ("英国 (London / en-GB)", "Europe/London", "en-GB"),
        ("德国 (Berlin / de-DE)", "Europe/Berlin", "de-DE"),
        ("香港 (Hong Kong / zh-HK)", "Asia/Hong_Kong", "zh-HK"),
        ("台湾 (Taipei / zh-TW)", "Asia/Taipei", "zh-TW"),
    ]


    class ProfileDialog(QDialog):
        def __init__(self, parent=None, account="", proxy="", tz="America/Los_Angeles", locale="en-US", note="", qr_sms_helper=False, edit=False):
            super().__init__(parent)
            self.setWindowTitle("编辑账号" if edit else "新建 Camoufox 账号")
            self.setMinimumWidth(460)

            layout = QVBoxLayout(self)
            form = QFormLayout()

            self.account_edit = QLineEdit(account)
            self.account_edit.setPlaceholderText("例如 google-01（仅字母、数字、._-）")
            self.account_edit.setReadOnly(edit)
            form.addRow("账号名称:", self.account_edit)

            self.proxy_edit = QLineEdit(proxy)
            self.proxy_edit.setPlaceholderText("socks5h://user:pass@host:port 或 http://127.0.0.1:7890（留空直连）")
            form.addRow("代理地址:", self.proxy_edit)

            self.preset_combo = QComboBox()
            self.preset_combo.addItem("自定义", None)
            matched_idx = 0
            for idx, (label, p_tz, p_loc) in enumerate(PRESETS, start=1):
                self.preset_combo.addItem(label, (p_tz, p_loc))
                if p_tz == tz and p_loc == locale:
                    matched_idx = idx
            self.preset_combo.setCurrentIndex(matched_idx)
            self.preset_combo.currentIndexChanged.connect(self._apply_preset)
            form.addRow("地区预设:", self.preset_combo)

            self.tz_edit = QLineEdit(tz)
            self.locale_edit = QLineEdit(locale)
            form.addRow("时区 (TZ):", self.tz_edit)
            form.addRow("语言 (Locale):", self.locale_edit)

            self.note_edit = QLineEdit(note)
            self.note_edit.setPlaceholderText("可选备注（如邮箱/用途）")
            form.addRow("备注:", self.note_edit)

            self.qr_helper_check = QCheckBox("启用 Google QR 降级短信扩展（会在 accounts.google.com 伪装 iPad）")
            self.qr_helper_check.setChecked(bool(qr_sms_helper))
            form.addRow("扩展:", self.qr_helper_check)

            layout.addLayout(form)

            buttons = QDialogButtonBox(
                QDialogButtonBox.StandardButton.Ok | QDialogButtonBox.StandardButton.Cancel
            )
            buttons.accepted.connect(self._on_accept)
            buttons.rejected.connect(self.reject)
            layout.addWidget(buttons)

        def _apply_preset(self, index: int) -> None:
            data = self.preset_combo.itemData(index)
            if data:
                self.tz_edit.setText(data[0])
                self.locale_edit.setText(data[1])

        def _on_accept(self) -> None:
            name = self.account_edit.text().strip()
            if not cc.valid_name(name):
                QMessageBox.warning(self, "名称无效", "账号名称只能包含字母、数字、点、下划线和连字符。")
                return
            proxy = self.proxy_edit.text().strip()
            if proxy:
                try:
                    cc.validate_proxy_url(proxy)
                except ValueError as exc:
                    QMessageBox.warning(self, "代理无效", str(exc))
                    return
            self.accept()


    class CamoufoxManager(QMainWindow):
        def __init__(self):
            super().__init__()
            self.setWindowTitle("Camoufox 多账号指纹管理")
            self.resize(960, 520)

            central = QWidget()
            self.setCentralWidget(central)
            root = QVBoxLayout(central)

            header = QLabel("每个账号拥有独立 Profile 目录、固定硬件指纹及独立代理（双击条目直接启动）")
            root.addWidget(header)

            self.table = QTableWidget(0, 6)
            self.table.setHorizontalHeaderLabels(["账号", "备注", "代理", "时区 / 语言", "屏幕", "WebGL 显卡指纹"])
            self.table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)
            self.table.setSelectionMode(QTableWidget.SelectionMode.SingleSelection)
            self.table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
            self.table.horizontalHeader().setSectionResizeMode(QHeaderView.ResizeMode.Interactive)
            self.table.horizontalHeader().setStretchLastSection(True)
            self.table.itemDoubleClicked.connect(lambda _: self.launch_selected())
            root.addWidget(self.table)

            btn_bar = QHBoxLayout()
            for text, slot in [
                ("新建账号", self.create_profile),
                ("启动窗口", self.launch_selected),
                ("编辑代理/地区", self.edit_selected),
                ("重随指纹", self.reroll_fingerprint),
                ("删除账号", self.delete_selected),
                ("刷新", self.refresh),
            ]:
                btn = QPushButton(text)
                btn.clicked.connect(slot)
                btn_bar.addWidget(btn)
            root.addLayout(btn_bar)

            self.refresh()

        def _selected_account(self) -> str | None:
            rows = self.table.selectionModel().selectedRows()
            if not rows:
                return None
            return self.table.item(rows[0].row(), 0).text()

        def refresh(self) -> None:
            self.table.setRowCount(0)
            if not cc.BASE_DIR.exists():
                return
            for p in sorted(cc.BASE_DIR.iterdir()):
                if not p.is_dir():
                    continue
                meta_file = p / "meta.json"
                fp_file = p / "fingerprint.json"
                meta = json.loads(meta_file.read_text(encoding="utf-8")) if meta_file.exists() else {}
                fp = json.loads(fp_file.read_text(encoding="utf-8")) if fp_file.exists() else {}

                row = self.table.rowCount()
                self.table.insertRow(row)
                vals = [
                    p.name,
                    meta.get("note", ""),
                    cc.mask_proxy_url(meta.get("proxy")),
                    f"{fp.get('timezone', '-')} ({fp.get('navigator.language') or fp.get('locale:all', '-')})",
                    f"{fp.get('screen.width', '?')}x{fp.get('screen.height', '?')}",
                    fp.get("webGl:renderer", "-"),
                ]
                for col, v in enumerate(vals):
                    self.table.setItem(row, col, QTableWidgetItem(str(v)))
            self.table.resizeColumnsToContents()

        def create_profile(self) -> None:
            dlg = ProfileDialog(self)
            if dlg.exec() != QDialog.DialogCode.Accepted:
                return
            name = dlg.account_edit.text().strip()
            profile_root = cc.BASE_DIR / name
            if profile_root.exists():
                QMessageBox.warning(self, "已存在", f"账号 {name} 已存在。")
                return
            ff_profile = profile_root / "profile"
            ff_profile.mkdir(parents=True, exist_ok=True)
            tz = dlg.tz_edit.text().strip() or "America/Los_Angeles"
            locale = dlg.locale_edit.text().strip() or "en-US"
            proxy = dlg.proxy_edit.text().strip()
            note = dlg.note_edit.text().strip()
            qr_helper = dlg.qr_helper_check.isChecked()

            fp = cc.generate_fingerprint(tz, locale)
            (profile_root / "fingerprint.json").write_text(
                json.dumps(fp, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
            )
            (profile_root / "meta.json").write_text(
                json.dumps({"proxy": proxy, "note": note, "qr_sms_helper": qr_helper}, indent=2, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
            cc.write_user_js(ff_profile, proxy or None, enable_extensions=qr_helper)
            cc.sync_extensions(ff_profile, enabled=qr_helper)
            self.refresh()

        def edit_selected(self) -> None:
            name = self._selected_account()
            if not name:
                return
            profile_root = cc.BASE_DIR / name
            meta_file = profile_root / "meta.json"
            fp_file = profile_root / "fingerprint.json"
            meta = json.loads(meta_file.read_text(encoding="utf-8")) if meta_file.exists() else {}
            fp = json.loads(fp_file.read_text(encoding="utf-8")) if fp_file.exists() else {}
            cur_locale = fp.get("navigator.language") or str(fp.get("locale:all") or "en-US").split(",")[0].strip() or "en-US"

            dlg = ProfileDialog(
                self,
                account=name,
                proxy=meta.get("proxy", ""),
                tz=fp.get("timezone", "America/Los_Angeles"),
                locale=cur_locale,
                note=meta.get("note", ""),
                qr_sms_helper=bool(meta.get("qr_sms_helper", False)),
                edit=True,
            )
            if dlg.exec() != QDialog.DialogCode.Accepted:
                return

            tz = dlg.tz_edit.text().strip() or "America/Los_Angeles"
            locale = dlg.locale_edit.text().strip() or "en-US"
            proxy = dlg.proxy_edit.text().strip()
            note = dlg.note_edit.text().strip()
            qr_helper = dlg.qr_helper_check.isChecked()

            fp, _ = cc.sanitize_fingerprint(fp)
            fp["timezone"] = tz
            cc.apply_locale_to_fingerprint(fp, locale)
            fp_file.write_text(json.dumps(fp, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            meta_file.write_text(
                json.dumps({"proxy": proxy, "note": note, "qr_sms_helper": qr_helper}, indent=2, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
            cc.write_user_js(profile_root / "profile", proxy or None, enable_extensions=qr_helper)
            cc.sync_extensions(profile_root / "profile", enabled=qr_helper)
            self.refresh()

        def reroll_fingerprint(self) -> None:
            name = self._selected_account()
            if not name:
                return
            if QMessageBox.question(self, "确认", f"重新生成 {name} 的设备指纹？已登录网站可能要求重新验证。") != QMessageBox.StandardButton.Yes:
                return
            fp_file = cc.BASE_DIR / name / "fingerprint.json"
            old = json.loads(fp_file.read_text(encoding="utf-8")) if fp_file.exists() else {}
            cur_locale = old.get("navigator.language") or str(old.get("locale:all") or "en-US").split(",")[0].strip() or "en-US"
            fp = cc.generate_fingerprint(old.get("timezone", "America/Los_Angeles"), cur_locale)
            fp_file.write_text(json.dumps(fp, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            self.refresh()

        def delete_selected(self) -> None:
            name = self._selected_account()
            if not name:
                return
            if QMessageBox.question(self, "删除确认", f"确定彻底删除账号 {name} 及其本地 Cookie / 指纹数据？") != QMessageBox.StandardButton.Yes:
                return
            shutil.rmtree(cc.BASE_DIR / name, ignore_errors=True)
            self.refresh()

        def launch_selected(self) -> None:
            name = self._selected_account()
            if not name:
                return
            log_path = cc.BASE_DIR / name / "launcher.log"
            log_path.parent.mkdir(parents=True, exist_ok=True)
            with log_path.open("a", encoding="utf-8") as log_f:
                subprocess.Popen(
                    [LAUNCHER_BIN, name],
                    start_new_session=True,
                    stdout=log_f,
                    stderr=subprocess.STDOUT,
                )


    def main() -> int:
        parser = argparse.ArgumentParser(prog="camoufox-manager")
        parser.add_argument("--smoke-test", action="store_true", help=argparse.SUPPRESS)
        args, qt_args = parser.parse_known_args()

        app = QApplication([sys.argv[0], *qt_args])
        win = CamoufoxManager()
        if args.smoke_test:
            win.close()
            return 0
        win.show()
        return app.exec()


    if __name__ == "__main__":
        raise SystemExit(main())
  '';
in
guiScript
