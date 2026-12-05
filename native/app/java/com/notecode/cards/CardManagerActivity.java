package com.notecode.cards;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.content.Intent;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.data.WorkspacePaths;
import com.notecode.docs.EditorActivity;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.CardQuery;
import com.notecode.util.Texts;
import com.notecode.util.Radius;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** 卡片管理器：搜索 / 状态筛选 / 按到期排序 / 单张操作 / 多选批量。 */
public class CardManagerActivity extends Activity implements CardRows.Host {
    private CardStore store;
    private EditText search;
    private LinearLayout chips;
    private ListView list;
    private CardRows adapter;
    private String stateFilter = CardQuery.ALL;
    private final Set<String> selected = new LinkedHashSet<String>();
    private boolean selecting;
    private LinearLayout topHolder;
    private List<CardInfo> shown = new ArrayList<CardInfo>();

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

        topHolder = new LinearLayout(this);
        topHolder.setOrientation(LinearLayout.VERTICAL);
        root.addView(topHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        search = new EditText(this);
        search.setHint(R.string.ne_card_search_hint);
        search.setTextColor(Ui.TEXT);
        search.setHintTextColor(Ui.TEXT3);
        search.setTextSize(14);
        search.setSingleLine(true);
        search.setBackground(Ui.roundBorder(this, Ui.ELEV, Radius.FIELD));
        search.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 8));
        search.addTextChangedListener(new TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int a, int b, int c) {
            }

            @Override
            public void onTextChanged(CharSequence s, int a, int b, int c) {
            }

            @Override
            public void afterTextChanged(Editable s) {
                render();
            }
        });
        LinearLayout searchWrap = new LinearLayout(this);
        searchWrap.setPadding(Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12), Ui.dp(this, 4));
        searchWrap.addView(search, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(searchWrap);

        chips = new LinearLayout(this);
        chips.setOrientation(LinearLayout.HORIZONTAL);
        chips.setPadding(Ui.dp(this, 12), Ui.dp(this, 4), Ui.dp(this, 12), Ui.dp(this, 8));
        root.addView(chips);

        adapter = new CardRows(this, this);
        list = new ListView(this);
        list.setDivider(null);
        list.setBackground(Ui.background(list.getContext()));
        list.setAdapter(adapter);
        list.setOnItemClickListener(new android.widget.AdapterView.OnItemClickListener() {
            @Override
            public void onItemClick(android.widget.AdapterView<?> p, View v, int pos, long id) {
                CardInfo c = shown.get(pos);
                if (selecting) {
                    toggle(c.id);
                } else {
                    detail(c);
                }
            }
        });
        list.setOnItemLongClickListener(new android.widget.AdapterView.OnItemLongClickListener() {
            @Override
            public boolean onItemLongClick(android.widget.AdapterView<?> p, View v, int pos,
                                           long id) {
                if (!selecting) {
                    selecting = true;
                    selected.clear();
                    render();
                }
                toggle(shown.get(pos).id);
                return true;
            }
        });
        root.addView(list, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        render();
    }

    // ── 渲染 ─────────────────────────────────────
    private void render() {
        shown = CardQuery.query(store.cards(), search.getText().toString(), stateFilter);
        selected.retainAll(ids());
        if (selecting && selected.isEmpty()) selecting = false;
        adapter.setData(shown, selecting, selected);
        renderTop();
        renderChips();
    }

    private Set<String> ids() {
        Set<String> out = new LinkedHashSet<String>();
        for (CardInfo c : shown) out.add(c.id);
        return out;
    }

    private void renderTop() {
        topHolder.removeAllViews();
        if (!selecting) {
            LinearLayout bar = Design.topBar(this, getString(R.string.ne_card_manager));
            TextView count = Ui.action(this, String.valueOf(shown.size()));
            bar.addView(count);
            topHolder.addView(bar);
            return;
        }
        LinearLayout bar = Design.topBar(this, getString(R.string.ne_selected_count, selected.size()));
        bar.addView(action(getString(R.string.ne_select_all), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (selected.size() == shown.size()) selected.clear();
                else for (CardInfo c : shown) selected.add(c.id);
                render();
            }
        }));
        bar.addView(action(getString(R.string.ne_suspend), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                batchSuspend();
            }
        }));
        bar.addView(action(getString(R.string.ne_menu_delete), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                batchDelete();
            }
        }));
        bar.addView(action(getString(R.string.ne_cancel), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                exitSelecting();
            }
        }));
        topHolder.addView(bar);
    }

    private TextView action(String label, View.OnClickListener l) {
        TextView t = Ui.action(this, label);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = Ui.dp(this, 6);
        t.setLayoutParams(lp);
        t.setOnClickListener(l);
        return t;
    }

    private void renderChips() {
        chips.removeAllViews();
        String[] values = {CardQuery.ALL, CardQuery.NEW, CardQuery.LEARNING,
                CardQuery.REVIEW, CardQuery.SUSPENDED};
        for (final String value : values) {
            boolean active = value.equals(stateFilter);
            TextView chip = Ui.action(this, value);
            chip.setTextColor(active ? Ui.BG : Ui.TEXT2);
            chip.setBackground(Ui.round(this, active ? Ui.ACCENT2 : Ui.ELEV, Radius.CHIP));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = Ui.dp(this, 6);
            chip.setLayoutParams(lp);
            chip.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    stateFilter = value;
                    render();
                }
            });
            chips.addView(chip);
        }
    }

    @Override
    public void onMore(CardInfo card) {
        detail(card);
    }

    // ── 动作 ─────────────────────────────────────
    private void toggle(String id) {
        if (!selected.remove(id)) selected.add(id);
        if (selected.isEmpty()) exitSelecting();
        else render();
    }

    private void exitSelecting() {
        selecting = false;
        selected.clear();
        render();
    }

    private void batchSuspend() {
        for (String id : new ArrayList<String>(selected)) store.setSuspended(id, true);
        exitSelecting();
        Toast.makeText(this, R.string.ne_cards_suspended, Toast.LENGTH_SHORT).show();
    }

    private void batchDelete() {
        final int n = selected.size();
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_menu_delete)
                .setMessage(getString(R.string.ne_delete_cards_confirm, n))
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        for (String id : new ArrayList<String>(selected)) store.remove(id);
                        exitSelecting();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    private void detail(final CardInfo c) {
        String state = CardQuery.label(c.state);
        String due = c.due == null || c.due.isEmpty() ? "-" : c.due;
        String msg = getString(R.string.ne_card_detail,
                Texts.titleOf(c.source), c.deck, state, due,
                c.reps, c.lapses, c.suspended ? getString(R.string.ne_yes)
                        : getString(R.string.ne_no));
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_card_detail_title)
                .setMessage(msg)
                .setItems(new String[]{getString(R.string.ne_open_source),
                                getString(R.string.ne_suspend_toggle),
                                getString(R.string.ne_menu_delete)},
                        new DialogInterface.OnClickListener() {
                            @Override
                            public void onClick(DialogInterface d, int which) {
                                if (which == 0) {
                                    Intent i = new Intent(CardManagerActivity.this,
                                            EditorActivity.class);
                                    i.putExtra(EditorActivity.EXTRA_PATH, c.source);
                                    startActivity(i);
                                } else if (which == 1) {
                                    store.setSuspended(c.id, !c.suspended);
                                    render();
                                } else {
                                    store.remove(c.id);
                                    render();
                                }
                            }
                        })
                .show();
    }
}
