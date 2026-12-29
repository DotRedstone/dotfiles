#include <QAbstractItemView>
#include <QAbstractSpinBox>
#include <QCheckBox>
#include <QCoreApplication>
#include <QGuiApplication>
#include <QStyleHints>
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
#include <QAccessibilityHints>
#endif
#include <QDialog>
#include <QDialogButtonBox>
#include <QLineEdit>
#include <QPainter>
#include <QPlainTextEdit>
#include <QProxyStyle>
#include <QPushButton>
#include <QRadioButton>
#include <QSlider>
#include <QStyleFactory>
#include <QStyleOption>
#include <QStylePlugin>
#include <QTextEdit>
#include <QVariantAnimation>

namespace {
// Qt 5 和未转发桌面偏好的平台可按进程显式请求增强对比或减少动效。
bool highContrast() {
    static const bool requested = qEnvironmentVariableIntValue("WARDEN_HIGH_CONTRAST") == 1;
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
    return requested || QGuiApplication::styleHints()->accessibility()->contrastPreference() ==
                            Qt::ContrastPreference::HighContrast;
#else
    return requested;
#endif
}

bool reducedMotion() {
    static const bool requested = qEnvironmentVariableIntValue("WARDEN_REDUCED_MOTION") == 1;
#if QT_VERSION >= QT_VERSION_CHECK(6, 12, 0)
    return requested || QGuiApplication::styleHints()->accessibility()->motionPreference() ==
                            Qt::MotionPreference::ReducedMotion;
#else
    return requested;
#endif
}

// 应用运行时调用 setPalette() 可能绕过 polish，绘制时仍需尊重增强对比偏好。
QColor selection(const QPalette &pal) {
    return highContrast() ? pal.text().color() : pal.highlight().color();
}

QColor onSelection(const QPalette &pal) {
    return highContrast() ? pal.base().color() : pal.highlightedText().color();
}

QStyle *systemStyle() {
#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
    // 无程序名的 Qt 5 进程可能没有有效的 argv[0]。KF5 读取图标尺寸时会访问它。
    if (QCoreApplication::applicationName().isEmpty())
        return QStyleFactory::create(QStringLiteral("Fusion"));
#endif
    // 显式选基类，插件搜索路径不完整时也不能回到 QT_STYLE_OVERRIDE 递归创建自身。
    if (auto *breeze = QStyleFactory::create(QStringLiteral("Breeze")))
        return breeze;
    return QStyleFactory::create(QStringLiteral("Fusion"));
}

QColor blend(QColor bg, QColor fg, qreal ratio) {
    return QColor::fromRgbF(bg.redF() + (fg.redF() - bg.redF()) * ratio,
                            bg.greenF() + (fg.greenF() - bg.greenF()) * ratio,
                            bg.blueF() + (fg.blueF() - bg.blueF()) * ratio,
                            bg.alphaF() + (fg.alphaF() - bg.alphaF()) * ratio);
}

void panel(QPainter *p, QRectF rect, qreal radius, QColor fill, QColor edge = {}, int width = 1) {
    const qreal inset = edge.isValid() ? width * 0.5 : 0;
    rect.adjust(inset, inset, -inset, -inset);
    if (rect.isEmpty())
        return;
    p->save();
    p->setRenderHint(QPainter::Antialiasing);
    p->setBrush(fill);
    p->setPen(edge.isValid() ? QPen(edge, width) : QPen(Qt::NoPen));
    radius = qMin(radius, qMin(rect.width(), rect.height()) / 2);
    p->drawRoundedRect(rect, radius, radius);
    p->restore();
}

bool inlineEditor(const QWidget *w) {
    // 表格代理通常把编辑器放在 viewport 下。只检查最近两层，避免影响嵌套页面。
    auto *parent = w ? w->parentWidget() : nullptr;
    return parent && (qobject_cast<const QAbstractItemView *>(parent) ||
                      qobject_cast<const QAbstractItemView *>(parent->parentWidget()));
}

bool searchField(const QWidget *w) {
    auto *edit = qobject_cast<const QLineEdit *>(w);
    return edit && edit->isClearButtonEnabled() && qobject_cast<QDialog *>(edit->window());
}

bool multiLine(const QWidget *w) {
    return qobject_cast<const QPlainTextEdit *>(w) || qobject_cast<const QTextEdit *>(w);
}

void field(const QStyleOption *o, QPainter *p, bool search = false) {
    const auto &pal = o->palette;
    const bool enabled = o->state & QStyle::State_Enabled;
    const bool focus = enabled && (o->state & QStyle::State_HasFocus);
    const bool hover = enabled && (o->state & QStyle::State_MouseOver);
    const QColor edge = focus     ? pal.link().color()
                        : hover   ? pal.text().color()
                        : enabled ? pal.light().color()
                                  : pal.midlight().color();
    const QColor bg = !enabled ? pal.window().color()
                      : search ? pal.button().color()
                               : pal.base().color();
    panel(p, o->rect, search ? o->rect.height() / 2.0 : 10, bg,
          highContrast() ? pal.text().color() : edge, focus ? (highContrast() ? 3 : 2) : 1);
}

class WardenStyle final : public QProxyStyle {
public:
    WardenStyle() : QProxyStyle(systemStyle()) {}

    int styleHint(StyleHint hint, const QStyleOption *o, const QWidget *w,
                  QStyleHintReturn *data = nullptr) const override {
        if ((hint == SH_Widget_Animate || hint == SH_Widget_Animation_Duration ||
             hint == SH_Menu_FadeOutOnHide || hint == SH_Menu_FlashTriggeredItem) &&
            reducedMotion())
            return 0;
        return QProxyStyle::styleHint(hint, o, w, data);
    }

    void polish(QWidget *w) override {
        QProxyStyle::polish(w);
        if (qobject_cast<QPushButton *>(w) && styleHint(SH_Widget_Animate, nullptr, w))
            w->installEventFilter(this);
    }

    void unpolish(QWidget *w) override {
        w->removeEventFilter(this);
        delete transitions.take(w);
        QProxyStyle::unpolish(w);
    }

    bool eventFilter(QObject *object, QEvent *event) override {
        if (event->type() == QEvent::Enter || event->type() == QEvent::Leave) {
            auto *button = qobject_cast<QPushButton *>(object);
            if (button && button->isEnabled() && !button->isFlat() && !button->menu() &&
                !reducedMotion()) {
                const bool enter = event->type() == QEvent::Enter;
                auto *animation = transitions.value(button);
                if (!animation) {
                    animation = new QVariantAnimation(button);
                    transitions.insert(button, animation);
                    connect(animation, &QObject::destroyed, this,
                            [this, button] { transitions.remove(button); });
                    connect(animation, &QVariantAnimation::valueChanged, button,
                            [button] { button->update(); });
                    animation->setEasingCurve(QEasingCurve::OutCubic);
                }
                const auto start = animation->state() == QAbstractAnimation::Running
                                       ? animation->currentValue().toReal()
                                       : (enter ? 0.0 : 1.0);
                animation->stop();
                animation->setDuration(enter ? 120 : 90);
                animation->setStartValue(start);
                animation->setEndValue(enter ? 1.0 : 0.0);
                animation->start();
            }
        }
        return QProxyStyle::eventFilter(object, event);
    }

    int pixelMetric(PixelMetric metric, const QStyleOption *o, const QWidget *w) const override {
        const int base = QProxyStyle::pixelMetric(metric, o, w);
        if (metric == PM_DefaultFrameWidth && multiLine(w) && !inlineEditor(w))
            return qMax(base, 5);
        if (metric == PM_TabBarTabVSpace)
            return qMax(base, 14);
        return base;
    }

    void polish(QPalette &pal) override {
        QProxyStyle::polish(pal);
        if (highContrast()) {
            for (auto group : {QPalette::Active, QPalette::Inactive}) {
                pal.setColor(group, QPalette::Highlight, pal.color(group, QPalette::Text));
                pal.setColor(group, QPalette::HighlightedText, pal.color(group, QPalette::Base));
                pal.setColor(group, QPalette::Midlight, pal.color(group, QPalette::WindowText));
            }
        }
        // Matugen 默认复制三组颜色。仅在禁用色与正常色相同时补足层次。
        for (auto role : {QPalette::ButtonText, QPalette::Text, QPalette::WindowText}) {
            const auto fg = pal.color(QPalette::Active, role);
            const auto bg = role == QPalette::Text         ? QPalette::Base
                            : role == QPalette::ButtonText ? QPalette::Button
                                                           : QPalette::Window;
            if (pal.color(QPalette::Disabled, role) == fg)
                pal.setColor(
                    QPalette::Disabled, role,
                    blend(pal.color(QPalette::Disabled, bg), fg, highContrast() ? 0.75 : 0.58));
        }
    }

    QSize sizeFromContents(ContentsType type, const QStyleOption *o, const QSize &size,
                           const QWidget *w) const override {
        auto result = QProxyStyle::sizeFromContents(type, o, size, w);
        if (inlineEditor(w))
            return result;
        switch (type) {
        case CT_PushButton:
            if (w && qobject_cast<QDialogButtonBox *>(w->parentWidget()))
                return result.expandedTo(QSize(80, 38));
            return result.expandedTo(QSize(0, 34));
        case CT_LineEdit: {
            const auto *edit = qobject_cast<const QLineEdit *>(w);
            if (edit && edit->hasFrame())
                return result.expandedTo(QSize(0, searchField(w) ? 40 : 36));
            break;
        }
        case CT_ComboBox:
        case CT_SpinBox:
            return result.expandedTo(QSize(0, 36));
        default:
            break;
        }
        return result;
    }

    void drawPrimitive(PrimitiveElement pe, const QStyleOption *o, QPainter *p,
                       const QWidget *w) const override {
        if (pe == PE_PanelLineEdit && !inlineEditor(w)) {
            const auto *frame = qstyleoption_cast<const QStyleOptionFrame *>(o);
            if (frame && frame->lineWidth > 0) {
                field(o, p, searchField(w));
                return;
            }
        }
        if (pe == PE_Frame && !inlineEditor(w) && multiLine(w)) {
            const auto *frame = qstyleoption_cast<const QStyleOptionFrame *>(o);
            if (frame && frame->frameShape == QFrame::StyledPanel) {
                field(o, p);
                return;
            }
        }
        QProxyStyle::drawPrimitive(pe, o, p, w);
    }

    void drawControl(ControlElement ce, const QStyleOption *o, QPainter *p,
                     const QWidget *w) const override {
        // 保留基类的选中符号。只描出独立控件的键盘焦点，列表委托保持原样。
        if (((ce == CE_CheckBox && qobject_cast<const QCheckBox *>(w)) ||
             (ce == CE_RadioButton && qobject_cast<const QRadioButton *>(w))) &&
            (o->state & State_Enabled) && (o->state & State_HasFocus) &&
            (o->state & State_KeyboardFocusChange)) {
            QProxyStyle::drawControl(ce, o, p, w);
            const bool radio = ce == CE_RadioButton;
            const auto part = radio ? SE_RadioButtonIndicator : SE_CheckBoxIndicator;
            const auto rect = subElementRect(part, o, w);
            // Breeze 还会在轮廓上叠加选中色，正文色保留明暗对比。
            panel(p, rect, radio ? rect.height() / 2.0 : 6, Qt::transparent,
                  o->palette.text().color(), 2);
            return;
        }
        // qtct 的 Highlight 是浅色选中背景。进度条需要更醒目的主色。
        if (ce == CE_ProgressBar && (o->state & State_Enabled)) {
            if (const auto *bar = qstyleoption_cast<const QStyleOptionProgressBar *>(o)) {
                QStyleOptionProgressBar tinted(*bar);
                tinted.palette.setColor(QPalette::Highlight, o->palette.link().color());
                QProxyStyle::drawControl(ce, &tinted, p, w);
                return;
            }
        }
        if (ce == CE_PushButton) {
            const auto *button = qstyleoption_cast<const QStyleOptionButton *>(o);
            // 带菜单、命令链接和扁平按钮保留基类的专用布局。
            if (button && !(button->features &
                            (QStyleOptionButton::HasMenu | QStyleOptionButton::CommandLinkButton |
                             QStyleOptionButton::Flat))) {
                const auto &pal = o->palette;
                const bool enabled = o->state & State_Enabled;
                const bool down = enabled && (o->state & State_Sunken);
                const bool active = enabled && (down || (o->state & State_On) ||
                                                (button->features & QStyleOptionButton::DefaultButton));
                const bool focus = enabled && (o->state & State_HasFocus);
                const bool dialog = w && qobject_cast<QDialogButtonBox *>(w->parentWidget());
                auto fill = active ? selection(pal) : pal.button().color();
                auto fg = active ? onSelection(pal) : pal.buttonText().color();
                auto *animation = reducedMotion() ? nullptr : transitions.value(w);
                const auto hover = animation && animation->state() == QAbstractAnimation::Running
                                       ? animation->currentValue().toReal()
                                       : ((o->state & State_MouseOver) ? 1.0 : 0.0);
                if (enabled)
                    fill = blend(fill, fg, down ? 0.16 : 0.08 * hover);
                panel(p, o->rect, dialog ? (down ? 12 : 19) : (down ? 8 : 12), fill,
                      focus ? (highContrast() ? fg : pal.link().color()) : pal.midlight().color(),
                      focus ? (highContrast() ? 3 : 2) : 1);
                QStyleOptionButton label(*button);
                label.palette.setColor(QPalette::ButtonText, fg);
                label.palette.setColor(QPalette::WindowText, fg);
                label.rect = subElementRect(SE_PushButtonContents, o, w);
                QProxyStyle::drawControl(CE_PushButtonLabel, &label, p, w);
                return;
            }
        }
        if (ce == CE_DockWidgetTitle) {
            // 标题、关闭与浮动按钮仍由基类定位，兼容旋转的停靠标题。
            panel(p, o->rect.adjusted(1, 1, -1, -1), 8, o->palette.button().color());
        }
        if (ce == CE_ItemViewItem) {
            if (const auto *item = qstyleoption_cast<const QStyleOptionViewItem *>(o)) {
                const auto &pal = item->palette;
                const bool selected = item->state & State_Selected;
                const bool focus = item->state & State_HasFocus;
                const bool hover = item->state & State_MouseOver;
                const bool enabled = item->state & State_Enabled;
                // 保留日期格式、委托、树枝、勾选框和应用为单元格指定的语义背景。
                if (enabled && hover && !selected && item->backgroundBrush.style() == Qt::NoBrush)
                    panel(p, item->rect, 5, blend(pal.base().color(), pal.link().color(), 0.12));
                QStyleOptionViewItem view(*item);
                if (selected && enabled && highContrast()) {
                    view.palette.setColor(QPalette::Highlight, selection(pal));
                    view.palette.setColor(QPalette::HighlightedText, onSelection(pal));
                }
                QProxyStyle::drawControl(ce, &view, p, w);
                if (enabled && focus)
                    panel(p, item->rect, 4, Qt::transparent,
                          selected ? onSelection(pal) : pal.text().color(), highContrast() ? 2 : 1);
                return;
            }
        }
        if (ce == CE_HeaderSection) {
            const auto &pal = o->palette;
            const bool active = (o->state & State_Enabled) && (o->state & (State_On | State_Sunken));
            auto fill = active
                            ? blend(pal.button().color(), selection(pal), highContrast() ? 0.16 : 0.6)
                            : pal.button().color();
            if ((o->state & State_MouseOver) && (o->state & State_Enabled))
                fill = blend(fill, pal.buttonText().color(), 0.08);
            panel(p, o->rect, 0, fill, pal.midlight().color());
            return;
        }
        if (ce == CE_TabBarTab) {
            if (const auto *tab = qstyleoption_cast<const QStyleOptionTab *>(o)) {
                QStyleOptionTab label(*tab);
                const auto &pal = tab->palette;
                const bool selected = tab->state & State_Selected;
                const bool enabled = tab->state & State_Enabled;
                const bool focus = enabled && (tab->state & State_HasFocus);
                const bool hover = enabled && (tab->state & State_MouseOver);
                if (selected || hover || focus) {
                    const auto bg = selected && enabled ? selection(pal) : pal.button().color();
                    panel(p, tab->rect.adjusted(2, 2, -2, -2), 12, bg,
                          focus ? pal.link().color() : QColor(), 2);
                }
                if (selected && enabled)
                    label.palette.setColor(QPalette::WindowText, onSelection(pal));
                QProxyStyle::drawControl(CE_TabBarTabLabel, &label, p, w);
                return;
            }
        }
        QProxyStyle::drawControl(ce, o, p, w);
    }

    void drawComplexControl(ComplexControl cc, const QStyleOptionComplex *o, QPainter *p,
                            const QWidget *w) const override {
        if (cc == CC_GroupBox) {
            const auto *box = qstyleoption_cast<const QStyleOptionGroupBox *>(o);
            if (box && (box->subControls & SC_GroupBoxFrame) &&
                !(box->features & QStyleOptionFrame::Flat)) {
                auto frame = subControlRect(cc, o, SC_GroupBoxFrame, w);
                QRegion clip(frame);
                for (auto part : {SC_GroupBoxLabel, SC_GroupBoxCheckBox}) {
                    if (!(box->subControls & part))
                        continue;
                    auto r = subControlRect(cc, o, part, w);
                    if (!r.isEmpty())
                        clip -= r.adjusted(-4, -1, 4, 1);
                }
                p->save();
                p->setClipRegion(clip, Qt::IntersectClip);
                panel(p, frame, 12, Qt::transparent, box->palette.midlight().color());
                p->restore();
                QStyleOptionGroupBox label(*box);
                label.subControls &= ~SC_GroupBoxFrame;
                QProxyStyle::drawComplexControl(cc, &label, p, w);
                return;
            }
        }
        // 直接使用基类用于命中测试的矩形，支持 RTL、窄窗口和不同 DPI。
        if (cc == CC_ComboBox && !inlineEditor(w)) {
            const auto *combo = qstyleoption_cast<const QStyleOptionComboBox *>(o);
            if (combo && combo->frame) {
                if (o->subControls & SC_ComboBoxFrame)
                    field(o, p);
                if (o->subControls & SC_ComboBoxArrow)
                    arrow(cc, SC_ComboBoxArrow, PE_IndicatorArrowDown, o, p, w, true);
                return;
            }
        }
        if (cc == CC_SpinBox && !inlineEditor(w)) {
            const auto *spin = qstyleoption_cast<const QStyleOptionSpinBox *>(o);
            if (spin && spin->frame && spin->buttonSymbols == QAbstractSpinBox::UpDownArrows) {
                if (o->subControls & SC_SpinBoxFrame)
                    field(o, p);
                if (o->subControls & SC_SpinBoxUp)
                    arrow(cc, SC_SpinBoxUp, PE_IndicatorArrowUp, o, p, w,
                          spin->stepEnabled & QAbstractSpinBox::StepUpEnabled);
                if (o->subControls & SC_SpinBoxDown)
                    arrow(cc, SC_SpinBoxDown, PE_IndicatorArrowDown, o, p, w,
                          spin->stepEnabled & QAbstractSpinBox::StepDownEnabled);
                return;
            }
        }
        // Qt 5 Breeze 的已填充轨道采用浅色选区色，改用普通滑块的描边色。
#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
        const auto *track = cc == CC_Slider ? qstyleoption_cast<const QStyleOptionSlider *>(o) : nullptr;
        if (track && (o->state & State_Enabled) && (o->subControls & SC_SliderGroove) &&
            track->tickPosition == QSlider::NoTicks && qobject_cast<const QSlider *>(w) &&
            !highContrast()) {
            QStyleOptionSlider tinted(*track);
            tinted.palette.setColor(QPalette::Highlight, o->palette.link().color());
            QProxyStyle::drawComplexControl(cc, &tinted, p, w);
        } else
#endif
        {
            QProxyStyle::drawComplexControl(cc, o, p, w);
        }
        // 保留基类的轨道、刻度、焦点和命中区域。
        if (cc == CC_Slider && (o->subControls & SC_SliderHandle) && (o->state & State_Enabled)
            && qobject_cast<const QSlider *>(w)) {
            const auto *slider = qstyleoption_cast<const QStyleOptionSlider *>(o);
            if (!slider || slider->tickPosition != QSlider::NoTicks)
                return;
            const QRectF handle = subControlRect(cc, o, SC_SliderHandle, w);
            if (handle.width() != handle.height() || handle.width() < 8)
                return;
            const auto ink = highContrast() ? o->palette.text() : o->palette.link();
            p->save();
            p->setRenderHint(QPainter::Antialiasing);
            p->setPen(QPen(ink, 2));
            // 外缘始终标明手柄位置，实心中心单独指示焦点。
            p->setBrush((o->state & State_HasFocus) ? ink : QBrush(Qt::NoBrush));
            p->drawEllipse(handle.adjusted(1, 1, -1, -1));
            p->restore();
        }
    }

private:
    QHash<const QWidget *, QVariantAnimation *> transitions;
    void arrow(ComplexControl cc, SubControl sc, PrimitiveElement direction,
               const QStyleOptionComplex *o, QPainter *p, const QWidget *w, bool available) const {
        QStyleOption arrow(*o);
        arrow.rect = subControlRect(cc, o, sc, w);
        if (arrow.rect.isEmpty())
            return;
        if (!available || !(o->state & State_Enabled)) {
            arrow.state &= ~(State_Enabled | State_MouseOver | State_Sunken);
            arrow.palette.setCurrentColorGroup(QPalette::Disabled);
        } else if (!(o->activeSubControls & sc)) {
            arrow.state &= ~(State_MouseOver | State_Sunken);
        } else if (o->state & (State_MouseOver | State_Sunken)) {
            panel(p, arrow.rect.adjusted(2, 2, -2, -2), 7, selection(o->palette));
            arrow.palette.setColor(QPalette::WindowText, onSelection(o->palette));
            arrow.palette.setColor(QPalette::ButtonText, onSelection(o->palette));
        }
        QProxyStyle::drawPrimitive(direction, &arrow, p, w);
    }
};
} // namespace

class WardenPlugin final : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "warden.json")
public:
    QStyle *create(const QString &key) override {
        return key.compare(QStringLiteral("Warden"), Qt::CaseInsensitive) == 0 ? new WardenStyle
                                                                               : nullptr;
    }
};

#include "warden.moc"
