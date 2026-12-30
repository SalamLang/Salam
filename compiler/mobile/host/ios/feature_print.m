/* print: the system print window (see docs/design/DEVICE_APIS.md). The file is read before the call returns,
 * so the app may delete it right away. */

#include "salam_host_ios.h"

#if SALAM_HOST_PRINT

int salam_host_print_supported(void)
{
    return [UIPrintInteractionController isPrintingAvailable] ? 1 : 0;
}

int salam_host_print_show(const char *path, const char *title, const char *paper, int landscape, int grayscale,
                          int copies)
{
    (void)paper;
    (void)copies;
    NSString *file = path != NULL ? [NSString stringWithUTF8String:path] : nil;
    NSData *data = file != nil ? [NSData dataWithContentsOfFile:file] : nil;
    if (data == nil || ![UIPrintInteractionController canPrintData:data]) {
        return 0;
    }
    NSString *name = title != NULL ? [NSString stringWithUTF8String:title] : nil;
    if (name.length == 0) {
        name = file.lastPathComponent;
    }
    __block int shown = 0;
    run_main_sync(^{
        UIViewController *top = top_controller();
        if (top == nil) {
            return;
        }
        UIPrintInteractionController *window = [UIPrintInteractionController sharedPrintController];
        UIPrintInfo *info = [UIPrintInfo printInfo];
        info.jobName = name;
        info.outputType = grayscale ? UIPrintInfoOutputGrayscale : UIPrintInfoOutputGeneral;
        info.orientation = landscape ? UIPrintInfoOrientationLandscape : UIPrintInfoOrientationPortrait;
        window.printInfo = info;
        window.printingItem = data;
        if (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
            CGRect middle = CGRectMake(CGRectGetMidX(top.view.bounds), CGRectGetMidY(top.view.bounds), 1, 1);
            shown = [window presentFromRect:middle inView:top.view animated:YES completionHandler:nil] ? 1 : 0;
        } else {
            shown = [window presentAnimated:YES completionHandler:nil] ? 1 : 0;
        }
    });
    return shown;
}
#endif
