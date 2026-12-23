#include "buzz.h"
BUZZ_RUN {
    auto p = buzz::input();
    for (uint32_t i=0; i<size; ++i)
        if (p[i]>='a' && p[i]<='z') p[i]-=32;
    return buzz::result(p,size);
}
