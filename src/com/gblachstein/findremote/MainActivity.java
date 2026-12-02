package com.gblachstein.findremote;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.util.Log;

/** Opened by findremote://go. Asks the Sony TV to make its remote beep, then closes. */
public class MainActivity extends Activity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        try {
            startActivity(new Intent("com.sony.dtv.cdaadapter.intent.action.FIND_RC")
                    .setClassName("com.sony.dtv.assistantadapter",
                            "com.sony.dtv.assistantadapter.activity.ControlTvActivity"));
            Log.i("FindRemote", "Find remote request sent");
        } catch (RuntimeException e) {
            Log.e("FindRemote", "Could not start the Sony find remote screen", e);
        }
        finish();
    }
}
