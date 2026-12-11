// `stat-ecdf` fails when `pad` is not a boolean.
//
// expect: stat-ecdf: pad must be a boolean; got "yes"

#import "/lib.typ": stat-ecdf

#stat-ecdf(pad: "yes")
