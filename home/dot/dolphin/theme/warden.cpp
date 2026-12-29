#include <QAbstractItemDelegate>
#include <QAbstractItemView>
#include <QApplication>
#include <QContextMenuEvent>
#include <QFrame>
#include <QGraphicsView>
#include <QLayout>
#include <QPainter>
#include <QProxyStyle>
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
#include <QAccessibilityHints>
#include <QStyleHints>
#endif
#include <QStyleOption>
#include <QStylePlugin>
#include <QStyledItemDelegate>
#include <QTimer>
#include <QWidget>

// KIO 按视口坐标绘制文字，单改 QListView 的 spacing 会挤压图标与文字间隔。
// 在原始行内移动内容，保留右侧弹出设备按钮的坐标和整行点击范围。
class PlacesInset final : public QAbstractItemDelegate {
  public:
    static constexpr int inset = 12;
    explicit PlacesInset(QAbstractItemView *view) : QAbstractItemDelegate(view), view(view) {}
    QSize sizeHint(const QStyleOptionViewItem &opt, const QModelIndex &index) const override {
        auto size = view->itemDelegate()->sizeHint(opt, index);
        if (size.width() > 0)
            size.rwidth() += inset;
        return size;
    }
    void paint(QPainter *p, const QStyleOptionViewItem &opt,
               const QModelIndex &index) const override {
        auto row = opt;
        // KIO 用 Highlight 填充磁盘用量。未选中时改用壁纸主色，保留其高占用警告。
        if (!(row.state & QStyle::State_Selected) && (row.state & QStyle::State_Enabled)) {
            const auto primary = row.palette.color(QPalette::Active, QPalette::Link);
            row.palette.setColor(QPalette::Active, QPalette::Highlight, primary);
            row.palette.setColor(QPalette::Inactive, QPalette::Highlight, primary);
        }
        row.rect.setWidth(qMax(0, row.rect.width() - inset));
        p->save();
        if (row.direction == Qt::LeftToRight)
            p->translate(inset, 0);
        view->itemDelegate()->paint(p, row, index);
        p->restore();
    }

  private:
    QAbstractItemView *view;
};

// Qt 样式表会吞掉图形场景中没有 QWidget 的分支绘制请求。仅为目录树指定场景样式。
class BranchStyle final : public QProxyStyle {
  public:
    BranchStyle() : QProxyStyle(QStringLiteral("breeze")) {}
    void drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p,
                       const QWidget *widget) const override {
        if (pe == PE_PanelItemViewItem || pe == PE_FrameFocusRect) {
            qApp->style()->drawPrimitive(pe, opt, p, widget);
            return;
        }
        if (pe == PE_IndicatorBranch && !(opt->state & State_Children))
            return;
        if (pe == PE_IndicatorBranch) {
            p->save();
            p->setRenderHint(QPainter::Antialiasing);
            p->translate(opt->rect.center());
            if (opt->state & State_Open)
                p->rotate(90);
            else if (opt->direction == Qt::RightToLeft)
                p->rotate(180);
            p->setPen(
                QPen(opt->palette.windowText(), 1.8, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            p->drawPolyline(QPolygonF{{-2, -4}, {2, 0}, {-2, 4}});
            p->restore();
            return;
        }
        QProxyStyle::drawPrimitive(pe, opt, p, widget);
    }
};

class FilesStyle final : public QProxyStyle {
  public:
    FilesStyle() : QProxyStyle(QStringLiteral("breeze")) {
        // 仅在文件窗口内重新解析 QSS。全局重置样式会把代理替换回 Breeze。
        qApp->installEventFilter(this);
    }

    // Qt 单独布局搜索框的内嵌按钮，组合框还需为下拉区保留原有间距。
    int pixelMetric(PixelMetric metric, const QStyleOption *option = nullptr,
                    const QWidget *widget = nullptr) const override {
        if (metric == PM_MenuHMargin || metric == PM_MenuVMargin)
            return 11;
        if (metric == PM_MenuPanelWidth)
            return 0;
        if (metric == PM_LineEditIconMargin && widget && widget->inherits("QLineEdit")) {
            const auto parent = widget->parentWidget();
            if (!parent || !parent->inherits("QComboBox"))
                return 15;
        }
        return QProxyStyle::pixelMetric(metric, option, widget);
    }

    using QProxyStyle::polish;
    void polish(QWidget *widget) override {
        QProxyStyle::polish(widget);
        if (widget->inherits("KItemListContainerViewport") && widget->parentWidget() &&
            widget->parentWidget()->parentWidget() &&
            widget->parentWidget()->parentWidget()->inherits("FoldersPanel")) {
            auto *viewport = qobject_cast<QGraphicsView *>(widget);
            if (viewport && viewport->scene() &&
                !dynamic_cast<BranchStyle *>(viewport->scene()->style()))
                viewport->scene()->setStyle(new BranchStyle());
        }
        // KIO 下拉列表的默认委托会在选中底色外再绘制一层焦点框。
        if (widget->inherits("QComboBoxListView") && widget->parentWidget() &&
            fileCombo(widget->parentWidget()->parentWidget())) {
            auto list = qobject_cast<QAbstractItemView *>(widget);
            if (list && !list->itemDelegateForColumn(0))
                list->setItemDelegateForColumn(0, new QStyledItemDelegate(list));
        }
        if (widget->inherits("KFilePlacesView")) {
            auto view = qobject_cast<QAbstractItemView *>(widget);
            if (view && view->itemDelegate() && !view->itemDelegateForColumn(0))
                view->setItemDelegateForColumn(0, new PlacesInset(view));
        }
        if (widget->inherits("QComboBoxPrivateContainer")) {
            widget->setAttribute(Qt::WA_NoSystemBackground);
            if (auto frame = qobject_cast<QFrame *>(widget))
                frame->setFrameShape(QFrame::NoFrame);
        }
        if (widget->inherits("QMenu") || widget->inherits("QComboBoxPrivateContainer"))
            widget->setAttribute(Qt::WA_TranslucentBackground);
        // 文件选择器也加载 WardenFiles，仅改变 Dolphin 自己的菜单。
        if (!menuPreferenceReady && widget->inherits("QMenu") &&
            QGuiApplication::desktopFileName() == QStringLiteral("org.kde.dolphin"))
            initMenuPreference();
        if (widget->inherits("KUrlNavigator") && widget->layout())
            updatePathMargins(widget);
    }

    static void updatePathMargins(QWidget *widget) {
        // 窄窗口为搜索标题保留空间，避免进入淡出裁切区域。
        const bool narrow = widget->width() < 260;
        widget->layout()->setContentsMargins(narrow ? 10 : 16, 0, narrow ? 4 : 12, 0);
    }

    bool eventFilter(QObject *obj, QEvent *event) override {
        if (dolphinMenus)
            trackMenuFocus(obj, event);
        if (event->type() == QEvent::Resize && obj->inherits("KUrlNavigator")) {
            if (auto widget = qobject_cast<QWidget *>(obj); widget && widget->layout())
                updatePathMargins(widget);
        }
        if (obj == qApp && event->type() == QEvent::ApplicationPaletteChange && !pending) {
            pending = true;
            QTimer::singleShot(0, this, [this] {
                qApp->setStyleSheet(qApp->styleSheet());
                pending = false;
            });
        }
        return QProxyStyle::eventFilter(obj, event);
    }

    QSize sizeFromContents(ContentsType type, const QStyleOption *opt, const QSize &size,
                           const QWidget *widget) const override {
        auto result = QProxyStyle::sizeFromContents(type, opt, size, widget);
        if (type == CT_ComboBox && fileCombo(widget))
            result.setHeight(qMax(result.height(), 40));
        if (type == CT_MenuItem) {
            const auto item = qstyleoption_cast<const QStyleOptionMenuItem *>(opt);
            if (item && item->menuItemType == QStyleOptionMenuItem::Separator &&
                item->text.isEmpty())
                result.setHeight(dolphinMenus ? 9 : 6);
            else
                result.setHeight(qMax(result.height(), 35));
            result.rwidth() += 12;
        }
        return result;
    }

    static bool fileCombo(const QWidget *widget) {
        return widget && (widget->inherits("KFileFilterCombo") || widget->inherits("KUrlComboBox"));
    }

    QRect subControlRect(ComplexControl cc, const QStyleOptionComplex *opt, SubControl sub,
                         const QWidget *widget) const override {
        if (cc == CC_ComboBox && fileCombo(widget)) {
            auto r = opt->rect;
            if (sub == SC_ComboBoxArrow)
                return visualRect(opt->direction, r, r.adjusted(r.width() - 42, 0, 0, 0));
            if (sub == SC_ComboBoxEditField)
                return visualRect(opt->direction, r, r.adjusted(17, 4, -42, -4));
        }
        return QProxyStyle::subControlRect(cc, opt, sub, widget);
    }

    void drawComplexControl(ComplexControl cc, const QStyleOptionComplex *opt, QPainter *p,
                            const QWidget *widget) const override {
        if (cc != CC_ComboBox || !fileCombo(widget)) {
            QProxyStyle::drawComplexControl(cc, opt, p, widget);
            return;
        }
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        p->setBrush(opt->palette.base());
        p->setPen(opt->state & State_HasFocus ? QPen(opt->palette.link(), 2) : QPen(Qt::NoPen));
        p->drawRoundedRect(opt->rect.adjusted(1, 1, -1, -1), 18, 18);
        const auto arrow = subControlRect(cc, opt, SC_ComboBoxArrow, widget);
        p->translate(arrow.center());
        if (opt->state & State_On)
            p->rotate(180);
        p->setPen(QPen(opt->palette.windowText(), 1.8, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p->drawPolyline(QPolygonF{{-4, -2}, {0, 2}, {4, -2}});
        p->restore();
    }

    // 只在首次使用菜单时读取偏好。显式增强对比优先，绘制和输入事件只查缓存。
    void initMenuPreference() {
        menuPreferenceReady = true;
        if (qEnvironmentVariableIntValue("WARDEN_HIGH_CONTRAST") == 1)
            return;
#if QT_VERSION >= QT_VERSION_CHECK(6, 10, 0)
        const auto *hints = QGuiApplication::styleHints()->accessibility();
        dolphinMenus = hints->contrastPreference() != Qt::ContrastPreference::HighContrast;
        connect(hints, &QAccessibilityHints::contrastPreferenceChanged, this, [this](Qt::ContrastPreference value) {
            dolphinMenus = value != Qt::ContrastPreference::HighContrast;
            menuKeyboard = false;
            // QMenu 缓存动作几何，切换偏好时也需重新计算分隔间距。
            for (auto *window : QApplication::topLevelWidgets()) {
                if (window->inherits("QMenu"))
                    QCoreApplication::postEvent(window, new QEvent(QEvent::StyleChange));
            }
        });
#else
        dolphinMenus = true;
#endif
    }

    // QMenu 的方向键导航不设置 State_KeyboardFocusChange。只跟踪输入方式，不消费事件。
    void trackMenuFocus(QObject *obj, QEvent *event) {
        const auto type = event->type();
        if (type == QEvent::ContextMenu) {
            menuKeyboard = static_cast<QContextMenuEvent *>(event)->reason() == QContextMenuEvent::Keyboard;
        } else if (type == QEvent::MouseButtonPress) {
            menuKeyboard = false;
        } else if (type == QEvent::KeyPress || (menuKeyboard && type == QEvent::MouseMove)) {
            if (menuKeyboard != (type == QEvent::KeyPress) && obj->isWidgetType() && obj->inherits("QMenu")) {
                menuKeyboard = type == QEvent::KeyPress;
                static_cast<QWidget *>(obj)->update();
            }
        } else if (menuKeyboard && (type == QEvent::Show || type == QEvent::Hide) && obj->inherits("QMenu")) {
            // 子菜单展开或收起时父项仍处于选中状态，需重绘以转移焦点框。
            if (auto *popup = QApplication::activePopupWidget())
                popup->update();
        }
    }

    static QColor mix(const QColor &base, const QColor &ink, qreal amount) {
        return QColor::fromRgbF(base.redF() + (ink.redF() - base.redF()) * amount,
                                base.greenF() + (ink.greenF() - base.greenF()) * amount,
                                base.blueF() + (ink.blueF() - base.blueF()) * amount);
    }

    // 面板和状态层使用同一组活动色，禁用行不会改变整块菜单的底色。
    static QColor menuSurface(const QPalette &pal) {
        const auto base = pal.color(QPalette::Active, QPalette::Base);
        if (base.lightness() < 128)
            return mix(pal.color(QPalette::Active, QPalette::Window),
                       pal.color(QPalette::Active, QPalette::Button), 0.78);
        return mix(base, pal.color(QPalette::Active, QPalette::Link), 0.15);
    }

    void drawControl(ControlElement ce, const QStyleOption *opt, QPainter *p,
                     const QWidget *widget) const override {
        if (ce == CE_ShapedFrame && widget && widget->inherits("QComboBoxPrivateContainer"))
            return;
        // 保留 Breeze 的图标、快捷键、复选标记和子菜单箭头。
        if (ce == CE_MenuItem) {
            if (auto item = qstyleoption_cast<const QStyleOptionMenuItem *>(opt)) {
                const auto surface = dolphinMenus ? menuSurface(item->palette) : item->palette.window().color();
                const auto ink = item->palette.color(QPalette::Active, QPalette::WindowText);
                if (item->menuItemType == QStyleOptionMenuItem::Separator && item->text.isEmpty()) {
                    if (!dolphinMenus)
                        return;
                    const auto rect = item->rect.adjusted(12, 0, -12, 0);
                    p->fillRect(rect.left(), rect.center().y(), rect.width(), 1, mix(surface, ink, 0.20));
                    return;
                }
                QStyleOptionMenuItem row(*item);
                if (dolphinMenus && !(row.state & State_Enabled)) {
                    const auto muted = mix(surface, ink, 0.54);
                    row.palette.setColor(QPalette::Disabled, QPalette::WindowText, muted);
                    row.palette.setColor(QPalette::Disabled, QPalette::Text, muted);
                } else if (row.state & State_Selected && row.state & State_Enabled) {
                    const auto primary = row.palette.color(QPalette::Active, QPalette::Link);
                    const bool focus = dolphinMenus && menuKeyboard && widget == QApplication::activePopupWidget();
                    p->save();
                    p->setRenderHint(QPainter::Antialiasing);
                    if (dolphinMenus) {
                        p->setPen(focus ? QPen(primary, 2) : QPen(Qt::NoPen));
                        p->setBrush(mix(surface, primary, focus ? 0.24 : 0.17));
                        p->drawRoundedRect(QRectF(row.rect).adjusted(1, 2, -1, -2), 10, 10);
                        row.palette.setColor(QPalette::WindowText, ink);
                        row.palette.setColor(QPalette::Text, ink);
                    } else {
                        p->setPen(Qt::NoPen);
                        p->setBrush(row.palette.highlight());
                        p->drawRoundedRect(row.rect.adjusted(0, 1, 0, -1), 11, 11);
                        row.palette.setBrush(QPalette::WindowText, row.palette.highlightedText());
                        row.palette.setBrush(QPalette::Text, row.palette.highlightedText());
                    }
                    p->restore();
                    row.state &= ~State_Selected;
                }
                row.rect.adjust(6, 0, -6, 0);
                QProxyStyle::drawControl(ce, &row, p, widget);
                return;
            }
        }
        QProxyStyle::drawControl(ce, opt, p, widget);
    }

    void drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p,
                       const QWidget *widget) const override {
        if (pe == PE_FrameMenu)
            return;
        if (pe == PE_PanelMenu) {
            p->save();
            p->setRenderHint(QPainter::Antialiasing);
            p->setPen(Qt::NoPen);
            const QRectF panel = QRectF(opt->rect).adjusted(4, 3, -4, -5);
            for (int i = 4; i > 0; --i) {
                p->setBrush(QColor(0, 0, 0, 9));
                p->drawRoundedRect(panel.adjusted(-i, 1 - i, i, 1 + i), 20 + i, 20 + i);
            }
            p->setBrush(opt->palette.window());
            if (dolphinMenus) {
                const auto surface = menuSurface(opt->palette);
                const auto ink = opt->palette.color(QPalette::Active, QPalette::WindowText);
                p->setPen(QPen(mix(surface, ink, 0.32), 1));
                p->setBrush(surface);
            }
            p->drawRoundedRect(panel, 20, 20);
            p->restore();
            return;
        }
        if (pe == PE_PanelItemViewItem || pe == PE_FrameFocusRect) {
            // 位置栏通过选项传递视图，Dolphin 图标画布只提供 viewport 子控件。
            // 未识别的控件和紧凑列表保持 Breeze 的绘制路径。
            const auto item = qstyleoption_cast<const QStyleOptionViewItem *>(opt);
            const auto view = item && item->widget ? item->widget : widget;
            const bool places = view && view->inherits("KFilePlacesView");
            // 选择框的焦点矩形仅包围文字，交给原生样式，避免在文件名上再画一层胶囊。
            const auto viewport = view ? view->parentWidget() : nullptr;
            const auto list = viewport && viewport->inherits("KItemListContainerViewport")
                                  ? viewport->parentWidget()
                                  : nullptr;
            const bool folders =
                list && list->parentWidget() && list->parentWidget()->inherits("FoldersPanel");
            const bool grid =
                (pe == PE_PanelItemViewItem && view && view->inherits("KDirOperatorIconView")) ||
                (list && opt->rect.height() > 48);
            const bool focus = pe == PE_FrameFocusRect;
            if ((places || grid || folders) &&
                (focus || opt->state & (State_Selected | State_MouseOver))) {
                p->save();
                p->setRenderHint(QPainter::Antialiasing);
                p->setPen(Qt::NoPen);
                if (focus) {
                    if ((opt->state & State_KeyboardFocusChange) || !(opt->state & State_Selected))
                        p->setPen(QPen(opt->palette.link(), 2));
                    p->setBrush(Qt::NoBrush);
                } else {
                    p->setBrush(opt->palette.brush(opt->state & State_Selected ? QPalette::Highlight
                                                                               : QPalette::Button));
                }
                auto rect = QRectF(opt->rect).adjusted(1, 1, -1, -1);
                if (places && item && !focus) {
                    if (opt->direction == Qt::LeftToRight)
                        rect.adjust(-PlacesInset::inset, 0, 0, 0);
                    else
                        rect.adjust(0, 0, PlacesInset::inset, 0);
                }
                if (folders)
                    rect.setRight(qMin(rect.right(), qreal(view->width() - 12)));
                const auto radius = folders ? 9. : places ? rect.height() / 2 : 18.;
                p->drawRoundedRect(rect, radius, radius);
                p->restore();
                return;
            }
        }
        QProxyStyle::drawPrimitive(pe, opt, p, widget);
    }

  private:
    bool pending = false;
    bool menuPreferenceReady = false;
    bool dolphinMenus = false;
    bool menuKeyboard = false;
};
class Plugin : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "warden.json")
  public:
    QStyle *create(const QString &key) override {
        return key.toLower() == "wardenfiles" ? new FilesStyle : nullptr;
    }
};
#include "warden.moc"
