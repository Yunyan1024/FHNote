package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/** 导图树（纯逻辑）：Markdown 大纲 ↔ 节点树，与 Flutter 版格式一致（`- ` + 两空格缩进）。 */
public final class MindTree {
    /** 一个气泡节点。 */
    public static final class Node {
        public String text;
        public int level;
        public double x;
        public double y;
        public String color;
        public String shape = "rounded";
        public final List<Node> children = new ArrayList<Node>();

        public Node(String text, int level) {
            this.text = text;
            this.level = level;
        }

        public boolean hasPosition() {
            return x != 0 || y != 0;
        }
    }

    public final String title;
    public final Node root;

    private MindTree(String title) {
        this.title = title;
        this.root = new Node(title, -1);
    }

    /** 从大纲文本解析（`- 文本`，每级缩进两个空格）。 */
    public static MindTree parse(String title, String markdown) {
        MindTree tree = new MindTree(title == null ? "" : title);
        if (markdown == null) return tree;
        List<Node> stack = new ArrayList<Node>();
        List<Integer> levels = new ArrayList<Integer>();
        stack.add(tree.root);
        levels.add(-1);
        for (String raw : markdown.replace("\r\n", "\n").split("\n")) {
            String line = raw;
            if (line.trim().isEmpty()) continue;
            int indent = 0;
            while (indent < line.length() && line.charAt(indent) == ' ') indent++;
            String t = line.trim();
            if (!t.startsWith("- ")) continue;
            int level = indent / 2;
            Node node = new Node(t.substring(2).trim(), level);
            while (!levels.isEmpty() && levels.get(levels.size() - 1) >= level) {
                stack.remove(stack.size() - 1);
                levels.remove(levels.size() - 1);
            }
            stack.get(stack.size() - 1).children.add(node);
            stack.add(node);
            levels.add(level);
        }
        return tree;
    }

    /** 序列化回大纲文本。 */
    public String toMarkdown() {
        StringBuilder sb = new StringBuilder();
        for (Node n : root.children) write(sb, n, 0);
        return sb.toString();
    }

    private void write(StringBuilder sb, Node node, int indent) {
        for (int i = 0; i < indent; i++) sb.append("  ");
        sb.append("- ").append(node.text).append('\n');
        for (Node c : node.children) write(sb, c, indent + 1);
    }

    /** 深度优先扁平化（含根）。 */
    public List<Node> nodes() {
        List<Node> out = new ArrayList<Node>();
        collect(root, out);
        return out;
    }

    private void collect(Node n, List<Node> out) {
        out.add(n);
        for (Node c : n.children) collect(c, out);
    }

    /**
     * 给还没有坐标的节点排一个默认布局（根在左、子节点向右、纵向均分）。
     * 已有坐标的节点不动，避免覆盖用户摆好的位置。
     */
    public void autoLayout(double startX, double startY, double dx, double dy) {
        double cursor = startY;
        root.x = startX;
        root.y = cursor;
        for (Node n : root.children) {
            cursor = layout(n, root.x + dx, cursor, dx, dy);
            cursor += dy;
        }
    }

    private double layout(Node n, double x, double y, double dx, double dy) {
        if (!n.hasPosition()) {
            n.x = x;
            n.y = y;
        }
        double cursor = n.y;
        for (Node c : n.children) {
            cursor = layout(c, n.x + dx, cursor, dx, dy);
            cursor += dy * 0.8;
        }
        return Math.max(n.y, cursor);
    }

    /** 找某个文本节点（测试与演示用）。 */
    public Node find(String text) {
        for (Node n : nodes()) {
            if (n.text.equals(text)) return n;
        }
        return null;
    }
}
