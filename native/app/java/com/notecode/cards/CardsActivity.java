package com.notecode.cards;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import android.view.Gravity;
import com.notecode.ui.Ui;
import com.notecode.app.R;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** 闪卡页：按卡组列出「到期 / 总数」，点进去复习。 */
public class CardsActivity extends Activity {
    private CardStore store;
    private LinearLayout list;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        store = new CardStore(WorkspacePaths.root(this));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        LinearLayout bar = Ui.topBar(this, getString(R.string.ne_cards));
        TextView manage = Ui.action(this, getString(R.string.ne_card_manager));
        manage.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(CardsActivity.this, CardManagerActivity.class));
            }
        });
        bar.addView(manage);
        TextView add = Ui.action(this, "＋");
        add.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                addMenu();
            }
        });
        bar.addView(add);
        root.addView(bar);

        ScrollView sv = new ScrollView(this);
        sv.setBackground(Ui.background(sv.getContext()));
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 96));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(Design.bottomNav(this, 1));
        setContentView(root);
        Ui.fadeIn(root);
        render();
    }

    @Override
    protected void onResume() {
        super.onResume();
        render();
    }

    /** ＋ 菜单：与 Flutter 版一致（添加卡片 / 新建卡组），并把遮挡卡入口也收进来。 */
    private void addMenu() {
        final String[] items = {
                getString(R.string.ne_add_card),
                getString(R.string.ne_new_deck),
                getString(R.string.ne_add_occlusion),
        };
        Design.sheet(this, null, items, new Design.OnPick() {
            @Override
            public void onPick(int index) {
                if (index == 2) {
                    startActivity(new Intent(CardsActivity.this, OcclusionActivity.class));
                } else if (index == 1) {
                    AddCardDialog.show(CardsActivity.this, store, new AddCardDialog.OnSaved() {
                        @Override
                        public void saved() {
                            render();
                        }
                    });
                } else {
                    AddCardDialog.show(CardsActivity.this, store, new AddCardDialog.OnSaved() {
                        @Override
                        public void saved() {
                            render();
                        }
                    });
                }
            }
        });
    }

    private void render() {
        list.removeAllViews();
        List<CardInfo> cards = store.cards();
        long now = System.currentTimeMillis();
        Set<String> decks = new LinkedHashSet<String>(store.decks());
        if (decks.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText(R.string.ne_cards_empty);
            empty.setTextColor(Ui.TEXT2);
            empty.setTextSize(13.5f);
            empty.setLineSpacing(Ui.dp(this, 3), 1f);
            empty.setPadding(Ui.dp(this, 6), Ui.dp(this, 40), Ui.dp(this, 6), 0);
            list.addView(empty);
            return;
        }
        if (!decks.isEmpty()) list.addView(Design.section(this, getString(R.string.ne_deck_section)));
        for (final String deck : decks) {
            int total = 0;
            int due = 0;
            for (CardInfo c : cards) {
                if (!deck.equals(c.deck)) continue;
                total++;
                if (c.isDue(now)) due++;
            }
            list.addView(deckRow(deck, due, total));
            list.addView(Ui.divider(this));
        }
    }

    /** 卡组行右边的计数数字（Anki 那种只给数字、靠颜色区分的写法）。 */
    private TextView count(int value, int color) {
        TextView t = new TextView(this);
        t.setText(String.valueOf(value));
        t.setTextSize(14);
        t.setTypeface(Ui.font(this, 700));
        t.setTextColor(color);
        t.setGravity(Gravity.CENTER);
        t.setMinWidth(Ui.dp(this, 30));
        return t;
    }

    private LinearLayout deckRow(final String deck, int due, int total) {
        int learned = 0;
        int fresh = 0;
        int reviewing = 0;
        for (CardInfo c : store.cards()) {
            if (!deck.equals(c.deck)) continue;
            if ("newCard".equals(c.state)) fresh++;
            else if ("review".equals(c.state)) reviewing++;
            else learned++;
        }

        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.HORIZONTAL);
        card.setGravity(Gravity.CENTER_VERTICAL);
        card.setPadding(Ui.dp(this, 16), Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 14));
        card.setBackground(Ui.pressable(this));

        TextView name = new TextView(this);
        name.setText(deck);
        name.setTextSize(16);
        name.setTextColor(Ui.TEXT);
        name.setSingleLine(true);
        card.addView(name, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        // Anki 的招牌：右边三个带色数字（新卡蓝 / 学习中橙 / 待复习绿）
        card.addView(count(fresh, Ui.COUNT_NEW));
        card.addView(count(learned, Ui.COUNT_LEARN));
        card.addView(count(reviewing, Ui.COUNT_DUE));

        TextView arrow = new TextView(this);
        arrow.setText("›");
        arrow.setTextSize(16);
        arrow.setTextColor(Ui.TEXT3);
        card.addView(arrow);

        card.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent i = new Intent(CardsActivity.this, ReviewActivity.class);
                i.putExtra(ReviewActivity.EXTRA_DECK, deck);
                startActivity(i);
            }
        });
        return card;
    }
}
