package com.notecode.data;

import com.notecode.util.MindTree;
import com.notecode.util.Paths;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/** 导图存储：正文 `Mindmaps/<名字>.md`（大纲）+ 侧车 `.notecode/mindmaps/<名字>.json`（坐标/颜色）。 */
public final class MindmapStore {
    private static final String DIR = "Mindmaps";
    private final NoteRepository notes;

    public MindmapStore(NoteRepository notes) {
        this.notes = notes;
    }

    /** 所有导图名字。 */
    public List<String> mindmaps() {
        List<String> out = new ArrayList<String>();
        File dir = new File(notes.rootPath(), DIR);
        File[] children = dir.listFiles();
        if (children == null) return out;
        for (File f : children) {
            String name = f.getName();
            if (f.isFile() && name.endsWith(".md")) {
                out.add(name.substring(0, name.length() - 3));
            }
        }
        Collections.sort(out);
        return out;
    }

    /** 读整棵树（有侧车就还原坐标/颜色，没有就自动布局）。 */
    public MindTree load(String name) {
        String outline = notes.read(Paths.join(DIR, name + ".md"));
        MindTree tree = MindTree.parse(name, outline);
        String sidecar = notes.read(Paths.join(".notecode", Paths.join("mindmaps", name + ".json")));
        if (sidecar.trim().isEmpty()) {
            tree.autoLayout(40, 40, 170, 56);
            return tree;
        }
        try {
            apply(tree, new JSONObject(sidecar));
        } catch (Exception ignored) {
        }
        tree.autoLayout(40, 40, 170, 56);
        return tree;
    }

    private void apply(MindTree tree, JSONObject json) {
        JSONArray nodes = json.optJSONArray("nodes");
        if (nodes == null) return;
        List<MindTree.Node> tops = tree.root.children;
        for (int i = 0; i < nodes.length() && i < tops.size(); i++) {
            applyNode(tops.get(i), nodes.optJSONObject(i));
        }
    }

    private void applyNode(MindTree.Node node, JSONObject json) {
        if (json == null) return;
        node.x = json.optDouble("x", node.x);
        node.y = json.optDouble("y", node.y);
        node.color = json.optString("color", null);
        node.text = json.optString("text", node.text);
        JSONArray kids = json.optJSONArray("children");
        if (kids == null) return;
        for (int i = 0; i < kids.length() && i < node.children.size(); i++) {
            applyNode(node.children.get(i), kids.optJSONObject(i));
        }
    }

    /** 保存：大纲写回 md，坐标写侧车。 */
    public void save(String name, MindTree tree) {
        notes.write(Paths.join(DIR, name + ".md"), tree.toMarkdown());
        JSONObject json = new JSONObject();
        JSONArray nodes = new JSONArray();
        for (MindTree.Node n : tree.root.children) nodes.put(writeNode(n));
        try {
            json.put("title", name);
            json.put("nodes", nodes);
        } catch (Exception ignored) {
        }
        String text;
        try {
            text = json.toString(1);
        } catch (Exception e) {
            text = json.toString();
        }
        notes.write(Paths.join(".notecode", Paths.join("mindmaps", name + ".json")), text);
    }

    private JSONObject writeNode(MindTree.Node n) {
        JSONObject o = new JSONObject();
        try {
            o.put("text", n.text);
            o.put("level", n.level);
            o.put("x", n.x);
            o.put("y", n.y);
            if (n.color != null && !n.color.isEmpty()) o.put("color", n.color);
            o.put("shape", n.shape);
            if (!n.children.isEmpty()) {
                JSONArray kids = new JSONArray();
                for (MindTree.Node c : n.children) kids.put(writeNode(c));
                o.put("children", kids);
            }
        } catch (Exception ignored) {
        }
        return o;
    }

    /** 新建空导图（根 + 一个子节点）。 */
    public void create(String name) {
        MindTree tree = MindTree.parse(name, "- 中心主题\n");
        save(name, tree);
    }
}
