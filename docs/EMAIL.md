# Emails to students

Supabase sends them with the texts below, entered in the dashboard under **Authentication**, **Email Templates**. Changing this file changes nothing there.

## Confirm sign up

Subject:

```
Your Campus Connect code
```

Body:

```html
<h2>Welcome to Campus Connect</h2>
<p>Type this code in the app to confirm your account:</p>
<p style="font-size:32px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
<p>Or open this link: <a href="{{ .ConfirmationURL }}">Confirm my account</a></p>
<p>If you did not sign up, ignore this email.</p>
```

The code and the link expire together, after the time set under **Email OTP expiration**. Either one can be used once, and a newer email replaces both.

## Spam

On 31 December 2026 seven of 31 new students never confirmed. All use Gmail. On 2 January 2027 the owner's own confirmation email arrived in Gmail's spam folder, where its link could not be tapped. The code solves that part.

Landing in spam is a separate problem: the emails come from an ordinary Gmail address, sent by a server, in the name of an app with a domain of its own. The lasting fix is to send from `mycampusconnect.app` through a mail service, with its SPF, DKIM and DMARC records in the domain's settings.
