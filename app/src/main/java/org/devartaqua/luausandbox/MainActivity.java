package org.devartaqua.luausandbox;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.text.InputType;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;

public class MainActivity extends Activity {
    private static final String EXAMPLE = "local part = Instance.new(\"Part\")\n"
            + "part.Name = \"Box\"\n"
            + "part.Position = Vector3.new(0, 5, 0)\n"
            + "part.Parent = workspace\n\n"
            + "for i = 1, 3 do\n"
            + "\ttask.wait(1)\n"
            + "\tprint(`{part.Name} tick {i} at {part.Position}`)\n"
            + "end\n";

    private EditText code;
    private TextView output;
    private Button run;
    private Button check;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.rgb(30, 30, 36));

        LinearLayout bar = new LinearLayout(this);
        run = button(bar, "Run", v -> execute(false));
        check = button(bar, "Check", v -> execute(true));
        button(bar, "Stop", v -> Luau.stop());
        button(bar, "Clear", v -> output.setText(""));
        root.addView(bar);

        code = new EditText(this);
        code.setTypeface(Typeface.MONOSPACE);
        code.setTextSize(14);
        code.setTextColor(Color.WHITE);
        code.setGravity(Gravity.TOP | Gravity.START);
        code.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE
                | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        code.setText(getPreferences(MODE_PRIVATE).getString("code", EXAMPLE));
        root.addView(code, new LinearLayout.LayoutParams(-1, 0, 3));

        output = new TextView(this);
        output.setTypeface(Typeface.MONOSPACE);
        output.setTextColor(Color.rgb(150, 230, 160));
        output.setTextIsSelectable(true);
        output.setPadding(16, 16, 16, 16);
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(Color.rgb(18, 18, 22));
        scroll.addView(output);
        root.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 2));
        setContentView(root);

        // Used by the build's emulator test.
        if (getIntent().getBooleanExtra("autorun", false)) {
            code.setText(EXAMPLE);
            execute(false);
        }
    }

    private Button button(LinearLayout bar, String label, View.OnClickListener click) {
        Button b = new Button(this);
        b.setText(label);
        b.setOnClickListener(click);
        bar.addView(b, new LinearLayout.LayoutParams(0, -2, 1));
        return b;
    }

    private void execute(boolean typeCheck) {
        final byte[] source = code.getText().toString().getBytes(StandardCharsets.UTF_8);
        final byte[] mock = asset("roblox.luau");
        run.setEnabled(false);
        check.setEnabled(false);
        output.setText(typeCheck ? "Checking..." : "Running...");
        // A large stack: the type checker recurses deeply.
        new Thread(null, () -> {
            byte[] result = typeCheck ? Luau.check(source) : Luau.run(mock, source);
            String text = new String(result, StandardCharsets.UTF_8);
            Log.i("LuauSandbox", text);
            runOnUiThread(() -> {
                output.setText(text.isEmpty() ? "(no output)" : text);
                run.setEnabled(true);
                check.setEnabled(true);
            });
        }, "luau", 8 * 1024 * 1024).start();
    }

    private byte[] asset(String name) {
        try (InputStream in = getAssets().open(name)) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            for (int n; (n = in.read(buffer)) > 0; ) {
                out.write(buffer, 0, n);
            }
            return out.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    @Override
    protected void onPause() {
        super.onPause();
        getPreferences(MODE_PRIVATE).edit().putString("code", code.getText().toString()).apply();
    }

    @Override
    protected void onDestroy() {
        Luau.stop();
        super.onDestroy();
    }
}
