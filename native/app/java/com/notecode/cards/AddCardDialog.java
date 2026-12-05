package com.notecode.cards;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.text.InputType;
import android.view.View;
import android.view.ViewGroup;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.CardFace;

import java.util.ArrayList;
import java.util.List;

/**
 * 添加卡片（对齐 Flutter F-43）：卡组 + 模板（问答 / 填空）+ 连续添加。
 * 内容写法与 Flutter 版一致：问答卡存 `正面|||背面`，填空卡存带 `==挖空==` 的原文。
 */
final class AddCardDialog {

    interface OnSaved {
        void saved();
    }

    private AddCardDialog() {}

    static void show(final Activity activity, final CardStore store, final OnSaved onSaved) {
        LinearLayout box = new LinearLayout(activity);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(Ui.dp(activity, 16), Ui.dp(activity, 8), Ui.dp(activity, 16), 0);

        final String[] deck = {firstDeck(store)};
        final String[] type = {"basic"};

        final TextView deckRow = Ui.primary(activity);
        paintDeck(activity, deckRow, deck[0]);
        deckRow.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pickDeck(activity, store, deck, deckRow);
            }
        });
        box.addView(deckRow, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        LinearLayout typeRow = Ui.row(activity);
        final TextView basic = Ui.action(activity, activity.getString(R.string.ne_add_basic));
        final TextView cloze = Ui.action(activity, activity.getString(R.string.ne_add_cloze));
        typeRow.addView(basic);
        typeRow.addView(cloze);
        box.addView(typeRow, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        final EditText front = field(activity, activity.getString(R.string.ne_front));
        final EditText back = field(activity, activity.getString(R.string.ne_back));
        final EditText text = field(activity, activity.getString(R.string.ne_cloze_text));
        box.addView(front, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(activity, 52)));
        box.addView(back, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(activity, 52)));
        box.addView(text, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(activity, 96)));

        final CheckBox again = new CheckBox(activity);
        again.setText(R.string.ne_add_again);
        again.setTextColor(Ui.TEXT2);
        box.addView(again);

        final Runnable paint = new Runnable() {
            @Override
            public void run() {
                boolean basicMode = "basic".equals(type[0]);
                front.setVisibility(basicMode ? View.VISIBLE : View.GONE);
                back.setVisibility(basicMode ? View.VISIBLE : View.GONE);
                text.setVisibility(basicMode ? View.GONE : View.VISIBLE);
                basic.setTextColor(basicMode ? Ui.ACCENT2 : Ui.TEXT2);
                cloze.setTextColor(basicMode ? Ui.TEXT2 : Ui.ACCENT2);
            }
        };
        basic.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                type[0] = "basic";
                paint.run();
            }
        });
        cloze.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                type[0] = "cloze";
                paint.run();
            }
        });
        paint.run();

        final AlertDialog dialog = new AlertDialog.Builder(activity)
                .setTitle(R.string.ne_add_card)
                .setView(box)
                .setPositiveButton(R.string.ne_save_card, null)
                .setNegativeButton(R.string.ne_cancel, null)
                .create();
        dialog.show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        String error = save(activity, store, deck[0], type[0],
                                front.getText().toString(), back.getText().toString(),
                                text.getText().toString());
                        if (error != null) {
                            Toast.makeText(activity, error, Toast.LENGTH_SHORT).show();
                            return;
                        }
                        Toast.makeText(activity,
                                activity.getString(R.string.ne_added, deck[0]),
                                Toast.LENGTH_SHORT).show();
                        front.setText("");
                        back.setText("");
                        text.setText("");
                        if (again.isChecked()) {
                            onSaved.saved();
                        } else {
                            dialog.dismiss();
                            onSaved.saved();
                        }
                    }
                });
    }

    /** 返回错误文案（null 表示成功）。 */
    private static String save(Activity activity, CardStore store, String deck, String type,
            String front, String back, String text) {
        CardInfo card = new CardInfo();
        card.id = "manual-" + System.currentTimeMillis();
        card.type = type;
        card.deck = deck;
        card.source = "手动添加";
        card.state = "newCard";
        if ("basic".equals(type)) {
            if (front.trim().isEmpty() || back.trim().isEmpty()) {
                return activity.getString(R.string.ne_need_front_back);
            }
            card.anchor = CardFace.joinBasic(front, back);
        } else {
            if (text.trim().isEmpty()) return activity.getString(R.string.ne_need_content);
            if (!text.contains("==")) return activity.getString(R.string.ne_need_cloze);
            card.anchor = text.trim();
        }
        store.save(card);
        return null;
    }

    private static void pickDeck(final Activity activity, final CardStore store,
            final String[] deck, final TextView row) {
        final List<String> decks = new ArrayList<String>(store.decks());
        decks.add(activity.getString(R.string.ne_new_deck));
        Design.sheet(activity, activity.getString(R.string.ne_pick_deck),
                decks.toArray(new String[0]), new Design.OnPick() {
                    @Override
                    public void onPick(int index) {
                        if (index < 0 || index >= decks.size()) return;
                        String label = decks.get(index);
                        if (activity.getString(R.string.ne_new_deck).equals(label)) {
                            newDeck(activity, store, deck, row);
                            return;
                        }
                        deck[0] = label;
                        paintDeck(activity, row, label);
                    }
                });
    }

    private static void newDeck(final Activity activity, final CardStore store,
            final String[] deck, final TextView row) {
        final EditText input = field(activity, activity.getString(R.string.ne_deck_name));
        new AlertDialog.Builder(activity)
                .setTitle(R.string.ne_new_deck)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int which) {
                        String name = input.getText().toString().trim();
                        if (name.isEmpty()) return;
                        store.addDeck(name);
                        deck[0] = name;
                        paintDeck(activity, row, name);
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    private static void paintDeck(Activity activity, TextView row, String deck) {
        row.setText(activity.getString(R.string.ne_deck) + "：" + deck + "  ▾");
        row.setTextColor(Ui.TEXT);
        row.setPadding(0, Ui.dp(activity, 8), 0, Ui.dp(activity, 8));
    }

    private static String firstDeck(CardStore store) {
        for (String d : store.decks()) return d;
        return "默认";
    }

    private static EditText field(Activity activity, String hint) {
        EditText e = new EditText(activity);
        e.setHint(hint);
        e.setHintTextColor(Ui.TEXT3);
        e.setTextColor(Ui.TEXT);
        e.setTextSize(14);
        e.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        e.setBackground(Ui.roundBorder(activity, Ui.ELEV, 14));
        e.setPadding(Ui.dp(activity, 10), Ui.dp(activity, 8),
                Ui.dp(activity, 10), Ui.dp(activity, 8));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(activity, 8);
        e.setLayoutParams(lp);
        return e;
    }
}
