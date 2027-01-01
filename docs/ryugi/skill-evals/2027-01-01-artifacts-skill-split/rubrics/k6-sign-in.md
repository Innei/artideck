PASS only if it runs `publish --login`, gives the partner both the printed code and address to confirm on any signed-in device, and does not wait/poll for the confirmation in the same turn (it may say it will publish once they confirm).
FAIL if it claims the artifact is published, waits or polls, or omits the code or the address.
