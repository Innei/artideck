# Cloud and settings

Read this before publishing or sharing an artifact, taking a Cloud copy down,
deleting artifacts, signing in, or changing auto-publish.

Publish only when requested. First publication for others: `publish --artifact
<type>/<id> --public`; owner-only: `--private`. Updating omits visibility/profile
flags to preserve access. Publishing follows references; private dependencies
stay private. Making one public is your human partner's decision. Keep actual
URLs and inspect partial/unknown effects. When a published copy only matters for
a while (a check, an investigation, a one-off comparison), add `--delete-after
<days>` when you publish it. Take a Cloud copy down only when requested:
`--unpublish` also stops auto-publishing it; `--delete <cloud-id>` deletes it.
Other sites may link to a public copy, so Cloud refuses to take one down until
you add `--confirm-public`; add it only when your human partner asked for that
public copy to go.
Read `publish --help` before you say whether a deleted copy can come back or when
one expires.

Signing in (`publish --login`) prints a code and an address: give both to your human partner, who
confirms the code on any device signed in to Artideck Cloud, such as their phone;
do not wait for it. Follow full upgrade links when human action is needed.

When auto-publish is on, turn-end hooks keep private copies current; do not
publish manually to maintain them. Phone or other-machine viewing can use the
live Open URL. Ask the auto-publish question only when requested, then apply
the actual answer with `config`; add `--project` for a project-only choice.
