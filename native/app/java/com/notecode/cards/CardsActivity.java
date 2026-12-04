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
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 12), Ui.dp(this, 12), Ui.dp(this, 40));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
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
        LinearLayout row = Ui.row(this);
        LinearLayout col = Ui.textColumn(this);
        TextView title = Ui.primary(this);
        title.setText(deck);
        col.addView(title);
        TextView sub = Ui.secondary(this);
        sub.setText(getString(R.string.ne_due_total, due, total));
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        TextView go = Ui.action(this, due > 0 ? getString(R.string.ne_review) : getString(R.string.ne_browse));
        row.addView(go);
        row.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent i = new Intent(CardsActivity.this, ReviewActivity.class);
                i.putExtra(ReviewActivity.EXTRA_DECK, deck);
                startActivity(i);
            }
        });
        return row;
    }
}
