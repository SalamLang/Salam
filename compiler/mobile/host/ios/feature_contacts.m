/* contacts: the address book and its permission. Contacts is linked only when
 * the app reads contacts or asks for them (SALAM_HOST_CONTACTS). */

#include "salam_host_ios.h"

#if SALAM_HOST_CONTACTS
static int contacts_state(void)
{
    CNAuthorizationStatus s = [CNContactStore authorizationStatusForEntityType:CNEntityTypeContacts];
    if (s == CNAuthorizationStatusNotDetermined) {
        return 0;
    }
    return s == CNAuthorizationStatusAuthorized || (NSInteger)s == 4 ? 1 : 2;
}

static NSString *one_field(NSString *s)
{
    if (s == nil) {
        return @"";
    }
    s = [s stringByReplacingOccurrencesOfString:@"\x1e" withString:@" "];
    return [s stringByReplacingOccurrencesOfString:@"\x1f" withString:@" "];
}
#endif

const char *salam_host_contacts(void)
{
    static char *copy;
    free(copy);
    copy = NULL;
#if SALAM_HOST_CONTACTS
    @autoreleasepool {
        if (contacts_state() != 1) {
            return "";
        }
        NSArray *keys = @[ [CNContactFormatter descriptorForRequiredKeysForStyle:CNContactFormatterStyleFullName], CNContactPhoneNumbersKey, CNContactEmailAddressesKey ];
        CNContactFetchRequest *request = [[CNContactFetchRequest alloc] initWithKeysToFetch:keys];
        request.sortOrder = CNContactSortOrderUserDefault;
        NSMutableArray<NSString *> *records = [NSMutableArray new];
        NSError *error = nil;
        [[CNContactStore new] enumerateContactsWithFetchRequest:request
                                                          error:&error
                                                     usingBlock:^(CNContact *c, BOOL *stop) {
                                                         NSString *name = [CNContactFormatter stringFromContact:c style:CNContactFormatterStyleFullName];
                                                         NSString *phone = c.phoneNumbers.firstObject.value.stringValue;
                                                         NSString *mail = (NSString *)c.emailAddresses.firstObject.value;
                                                         [records addObject:[NSString stringWithFormat:@"%@\x1f%@\x1f%@", one_field(name), one_field(phone), one_field(mail)]];
                                                         if (records.count >= 5000) {
                                                             *stop = YES;
                                                         }
                                                     }];
        const char *utf8 = [records componentsJoinedByString:@"\x1e"].UTF8String;
        copy = utf8 != NULL ? strdup(utf8) : NULL;
    }
#endif
    return copy != NULL ? copy : "";
}

int salam_ios_contacts_perm(int ask)
{
#if SALAM_HOST_CONTACTS
    if (ask) {
        [[CNContactStore new] requestAccessForEntityType:CNEntityTypeContacts
                                       completionHandler:^(BOOL granted, NSError *err) {
                                           salam_host_post(SALAM_EV_DEVICE, 1, 0, 0, 0, 0, NULL);
                                       }];
        return 0;
    }
    return contacts_state();
#else
    (void)ask;
    return -1;
#endif
}
