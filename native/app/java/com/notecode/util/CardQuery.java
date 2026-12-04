package com.notecode.util;

import com.notecode.data.CardInfo;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/** 闪卡查询（纯逻辑）：搜索、状态筛选、排序。与 Flutter 版 card_query 行为对齐。 */
public final class CardQuery {
    public static final String ALL = "全部";
    public static final String NEW = "新卡";
    public static final String LEARNING = "学习中";
    public static final String REVIEW = "复习";
    public static final String SUSPENDED = "已暂停";

    private CardQuery() {}

    /** 搜索命中：来源路径或卡组名包含关键词（不区分大小写）。 */
    public static boolean matches(CardInfo c, String query) {
        if (query == null || query.trim().isEmpty()) return true;
        String q = query.trim().toLowerCase(java.util.Locale.US);
        return safe(c.source).toLowerCase(java.util.Locale.US).contains(q)
                || safe(c.deck).toLowerCase(java.util.Locale.US).contains(q)
                || safe(c.state).toLowerCase(java.util.Locale.US).contains(q);
    }

    private static String safe(String s) {
        return s == null ? "" : s;
    }

    /** 状态中文标签（列表展示用）。 */
    public static String label(String state) {
        if ("newCard".equals(state)) return NEW;
        if ("learning".equals(state)) return LEARNING;
        if ("review".equals(state)) return REVIEW;
        if ("relearning".equals(state)) return LEARNING;
        return ALL;
    }

    /** 按状态筛选；[filter] 传 [ALL] 或空表示全部。 */
    public static List<CardInfo> filterByState(List<CardInfo> cards, String filter) {
        List<CardInfo> out = new ArrayList<CardInfo>();
        if (filter == null || filter.isEmpty() || ALL.equals(filter)) return cards;
        for (CardInfo c : cards) {
            if (SUSPENDED.equals(filter)) {
                if (c.suspended) out.add(c);
            } else if (!c.suspended && label(c.state).equals(filter)) {
                out.add(c);
            }
        }
        return out;
    }

    /** 排序：暂停的排最后，然后按到期时间升序（越早到期越靠前）。 */
    public static List<CardInfo> sortByDue(List<CardInfo> cards) {
        List<CardInfo> out = new ArrayList<CardInfo>(cards);
        Collections.sort(out, new Comparator<CardInfo>() {
            @Override
            public int compare(CardInfo a, CardInfo b) {
                if (a.suspended != b.suspended) return a.suspended ? 1 : -1;
                Long da = CardInfo.parseIso(a.due);
                Long db = CardInfo.parseIso(b.due);
                long va = da == null ? 0 : da;
                long vb = db == null ? 0 : db;
                if (va != vb) return va < vb ? -1 : 1;
                return safe(a.source).compareToIgnoreCase(safe(b.source));
            }
        });
        return out;
    }

    /** 搜索 + 筛选 + 排序一次做完。 */
    public static List<CardInfo> query(List<CardInfo> cards, String query, String stateFilter) {
        List<CardInfo> out = new ArrayList<CardInfo>();
        for (CardInfo c : filterByState(cards, stateFilter)) {
            if (matches(c, query)) out.add(c);
        }
        return sortByDue(out);
    }
}
