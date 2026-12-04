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
        root.setBackgroundColor(Ui.BG);
        LinearLayout bar = Ui.topBar(this, getString(R.string.ne_cards));
        TextView manage = Ui.action(this, getString(R.string.ne_card_manager));
        manage.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(CardsActivity.this, CardManagerActivity.class));
            }
        });
        bar.addView(manage);
        TextView occ = Ui.action(this, getString(R.string.ne_add_occlusion));
        occ.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(CardsActivity.this, OcclusionActivity.class));
            }
        });
        bar.addView(occ);
        root.addView(bar);

        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 96));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(Design.bottomNav(this, 1));
        setContentView(root);
        render();
    }

    @Override
    protected void onResume() {
        super.onResume();
        render();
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
        card.setPadding(Ui.dp(this, 16), Ui.dp(this, 16), Ui.dp(this, 16), Ui.dp(this, 16));
        android.graphics.drawable.GradientDrawable bg;
        bg = Ui.round(this, Ui.ELEV, 8);
        bg.setStroke(Ui.dp(this, 1), Ui.BORDER);
        card.setBackground(bg);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(this, 10);
        card.setLayoutParams(lp);

        TextView icon = new TextView(this);
        icon.setText("▦");
        icon.setTextSize(18);
        icon.setTextColor(Ui.ACCENT);
        card.addView(icon);
        LinearLayout.LayoutParams iconLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        iconLp.rightMargin = Ui.dp(this, 14);
        icon.setLayoutParams(iconLp);

        TextView name = new TextView(this);
        name.setText(deck);
        name.setTextSize(16);
        name.setTextColor(Ui.TEXT);
        name.setSingleLine(true);
        card.addView(name, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView stats = new TextView(this);
        stats.setText(getString(R.string.ne_deck_stats, fresh, learned, reviewing));
        stats.setTextSize(12.5f);
        stats.setTextColor(Ui.TEXT3);
        card.addView(stats);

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
