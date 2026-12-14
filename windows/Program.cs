// FloatBrowser for Windows — a small always-on-top browser.
namespace FloatBrowser;

static class Program
{
    const string MutexName = "Local\\FloatBrowser.SingleInstance";
    const string ShowEventName = "Local\\FloatBrowser.Show";

    [STAThread]
    static void Main()
    {
        // Only one copy runs. Opening the app again shows the window of the copy that is already running.
        using var mutex = new Mutex(true, MutexName, out bool firstInstance);
        if (!firstInstance)
        {
            if (EventWaitHandle.TryOpenExisting(ShowEventName, out var existing)) existing.Set();
            return;
        }

        using var showEvent = new EventWaitHandle(false, EventResetMode.AutoReset, ShowEventName);

        ApplicationConfiguration.Initialize();
        var form = new MainForm();

        var listener = new Thread(() =>
        {
            while (true)
            {
                showEvent.WaitOne();
                if (form.IsDisposed) return;
                try { form.BeginInvoke(form.ShowFromOutside); } catch (InvalidOperationException) { return; }
            }
        }) { IsBackground = true };
        listener.Start();

        Application.Run(form);
    }
}
