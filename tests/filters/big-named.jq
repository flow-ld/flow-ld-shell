import "flow-ld" as fl;
{length: (fl::named_input("big") | length), bound: ($ARGS.named | has("big"))}
