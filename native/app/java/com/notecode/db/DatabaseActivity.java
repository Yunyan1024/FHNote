package com.notecode.db;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.DatabaseStore;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.DbSchema;

import java.util.List;

/** 多维表格：横向滚动表头 + 逐行单元格，点单元格改值，FAB 加行。 */
public class DatabaseActivity extends Activity {
    public static final String EXTRA_DB = "db";

    private static final int CELL_W = 130;
    private String db = "";
    private DatabaseStore store;
    private DbSchema.Table table;
    private LinearLayout sheet;
    private android.widget.EditText search;
    private String query = "";
    private boolean gallery;
    private String sortColumn = "";
    private boolean sortDesc;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        String extra = getIntent().getStringExtra(EXTRA_DB);
        if (extra != null) db = extra;
        NoteRepository notes = new FileNoteRepository(WorkspacePaths.root(this));
        store = new DatabaseStore(notes);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        LinearLayout bar = Design.topBar(this, db);
        TextView view = Ui.action(this, getString(gallery
                ? R.string.ne_db_view_table : R.string.ne_db_view_gallery));
        view.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                gallery = !gallery;
                render();
            }
        });
        bar.addView(view);
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        search = new android.widget.EditText(this);
        search.setHint(R.string.ne_db_search_hint);
        search.setTextColor(Ui.TEXT);
        search.setHintTextColor(Ui.TEXT3);
        search.setTextSize(13.5f);
        search.setSingleLine(true);
        search.setBackground(Ui.roundBorder(this, Ui.ELEV, 8));
        search.addTextChangedListener(new android.text.TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int a, int b, int c) {
            }

            @Override
            public void onTextChanged(CharSequence s, int a, int b, int c) {
            }

            @Override
            public void afterTextChanged(android.text.Editable s) {
                query = s.toString();
                render();
            }
        });
        LinearLayout searchWrap = new LinearLayout(this);
        searchWrap.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 4));
        searchWrap.addView(search, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(searchWrap);

        sheet = new LinearLayout(this);
        sheet.setOrientation(LinearLayout.VERTICAL);
        sheet.setPadding(Ui.dp(this, 8), Ui.dp(this, 8), Ui.dp(this, 8), Ui.dp(this, 96));
        HorizontalScrollView hsv = new HorizontalScrollView(this);
        hsv.setBackgroundColor(Ui.BG);
        ScrollView vsv = new ScrollView(this);
        vsv.setBackgroundColor(Ui.BG);
        vsv.addView(hsv);
        hsv.addView(sheet);
        root.addView(vsv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));

        TextView fab = Ui.fab(this);
        fab.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                addRow();
            }
        });
        LinearLayout fabWrap = new LinearLayout(this);
        fabWrap.setGravity(Gravity.END);
        fabWrap.setPadding(0, 0, Ui.dp(this, 16), Ui.dp(this, 12));
        fabWrap.addView(fab, Ui.lp(Ui.dp(this, 56), Ui.dp(this, 56)));
        root.addView(fabWrap);
        setContentView(root);
        render();
    }

    private void render() {
        table = store.schema(db);
        sheet.removeAllViews();
        List<DatabaseStore.Row> rows = com.notecode.util.DbQuery.filter(store.rows(db), query);
        if (!sortColumn.isEmpty()) {
            boolean numeric = false;
            for (DbSchema.Col c : table.columns) {
                if (c.name.equals(sortColumn)) numeric = com.notecode.util.DbQuery.isNumeric(c.type);
            }
            rows = com.notecode.util.DbQuery.sortBy(rows, sortColumn, numeric, sortDesc);
        }
        if (gallery) {
            sheet.addView(galleryBody(rows));
            return;
        }
        sheet.addView(headerRow());
        if (rows.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText(R.string.ne_db_empty);
            empty.setTextColor(Ui.TEXT2);
            empty.setTextSize(13);
            empty.setPadding(Ui.dp(this, 8), Ui.dp(this, 20), 0, 0);
            sheet.addView(empty);
            return;
        }
        for (DatabaseStore.Row row : rows) {
            sheet.addView(dataRow(row));
            sheet.addView(Ui.divider(this));
        }
    }

    /** 画廊视图：一行一张卡片，标题 + 各列值。 */
    private LinearLayout galleryBody(List<DatabaseStore.Row> rows) {
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        for (final DatabaseStore.Row row : rows) {
            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setBackground(Ui.round(this, Ui.ELEV, 10));
            card.setPadding(Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12), Ui.dp(this, 10));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = Ui.dp(this, 8);
            card.setLayoutParams(lp);
            TextView title = Ui.primary(this);
            title.setText(row.title);
            card.addView(title);
            for (DbSchema.Col c : table.columns) {
                String v = row.values.get(c.name);
                if (v == null || v.isEmpty()) continue;
                TextView line = Ui.secondary(this);
                line.setText(c.name + "：" + v);
                card.addView(line);
            }
            card.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    if (!table.columns.isEmpty()) editCell(row, table.columns.get(0));
                }
            });
            col.addView(card);
        }
        return col;
    }

    private LinearLayout headerRow() {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setBackgroundColor(Ui.SIDE);
        row.setPadding(0, Ui.dp(this, 8), 0, Ui.dp(this, 8));
        for (final DbSchema.Col col : table.columns) {
            TextView cell = new TextView(this);
            String arrow = col.name.equals(sortColumn) ? (sortDesc ? " ↓" : " ↑") : "";
            cell.setText(col.name + arrow);
            cell.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    if (col.name.equals(sortColumn)) {
                        sortDesc = !sortDesc;
                    } else {
                        sortColumn = col.name;
                        sortDesc = false;
                    }
                    render();
                }
            });
            cell.setTextSize(12.5f);
            cell.setTextColor(Ui.ACCENT2);
            cell.setTypeface(Typeface.DEFAULT_BOLD);
            cell.setWidth(Ui.dp(this, CELL_W));
            cell.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 8), 0);
            row.addView(cell);
        }
        return row;
    }

    private LinearLayout dataRow(final DatabaseStore.Row data) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
        for (final DbSchema.Col col : table.columns) {
            String value = data.values.get(col.name);
            TextView cell = new TextView(this);
            cell.setText(value == null ? "" : value);
            cell.setTextSize(13.5f);
            cell.setTextColor(Ui.TEXT);
            cell.setSingleLine(true);
            cell.setWidth(Ui.dp(this, CELL_W));
            cell.setPadding(Ui.dp(this, 8), Ui.dp(this, 10), Ui.dp(this, 8), Ui.dp(this, 10));
            cell.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    editCell(data, col);
                }
            });
            row.addView(cell);
        }
        return row;
    }

    private void editCell(final DatabaseStore.Row data, final DbSchema.Col col) {
        String current = data.values.get(col.name);
        if ("checkbox".equals(col.type)) {
            boolean on = "true".equalsIgnoreCase(current) || "1".equals(current);
            store.saveCell(db, data, col.name, on ? "false" : "true");
            render();
            return;
        }
        final EditText input = new EditText(this);
        input.setText(current == null ? "" : current);
        input.setTextColor(Ui.TEXT);
        new AlertDialog.Builder(this)
                .setTitle(col.name)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        store.saveCell(db, data, col.name, input.getText().toString().trim());
                        render();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    private void addRow() {
        final EditText input = new EditText(this);
        input.setHint(table.titleColumn());
        input.setTextColor(Ui.TEXT);
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_db_add_row)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        String title = input.getText().toString().trim();
                        if (title.isEmpty()) return;
                        store.createRow(db, title);
                        render();
                        Toast.makeText(DatabaseActivity.this, R.string.ne_db_row_added,
                                Toast.LENGTH_SHORT).show();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }
}
