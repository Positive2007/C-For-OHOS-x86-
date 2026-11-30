// 内置示例程序：覆盖解释器支持的全部特性，可直接点"运行"看结果

export class Example {
  title: string;
  code: string;
  constructor(title: string, code: string) {
    this.title = title;
    this.code = code;
  }
}

export class Examples {
  static all(): Example[] {
    const list: Example[] = [];
    list.push(new Example('① Hello World',
`#include <stdio.h>

int main() {
    printf("Hello, KaihongCpp!\\n");
    printf("开鸿上的 C 语言解释器\\n");
    return 0;
}`));
    list.push(new Example('② 变量与算术',
`#include <stdio.h>

int main() {
    int a = 17, b = 5;
    printf("a + b = %d\\n", a + b);
    printf("a - b = %d\\n", a - b);
    printf("a * b = %d\\n", a * b);
    printf("a / b = %d\\n", a / b);
    printf("a %% b = %d\\n", a % b);
    double d = 3.14159;
    printf("PI = %.3f\\n", d);
    return 0;
}`));
    list.push(new Example('③ 条件判断',
`#include <stdio.h>

int main() {
    int score = 86;
    if (score >= 90) {
        printf("等级: A 优秀\\n");
    } else if (score >= 80) {
        printf("等级: B 良好\\n");
    } else if (score >= 60) {
        printf("等级: C 及格\\n");
    } else {
        printf("等级: D 不及格\\n");
    }
    return 0;
}`));
    list.push(new Example('④ for 循环',
`#include <stdio.h>

int main() {
    int sum = 0;
    for (int i = 1; i <= 100; i++) {
        sum += i;
    }
    printf("1+2+...+100 = %d\\n", sum);

    printf("九九乘法表(部分):\\n");
    for (int i = 1; i <= 3; i++) {
        for (int j = 1; j <= 3; j++) {
            printf("%d*%d=%d  ", i, j, i*j);
        }
        printf("\\n");
    }
    return 0;
}`));
    list.push(new Example('⑤ while 与 break',
`#include <stdio.h>

int main() {
    int i = 0;
    while (1) {
        i++;
        if (i % 3 == 0) continue;
        if (i > 10) break;
        printf("%d ", i);
    }
    printf("\\n循环结束\\n");
    return 0;
}`));
    list.push(new Example('⑥ 函数',
`#include <stdio.h>

int max(int a, int b) {
    if (a > b) return a;
    return b;
}

int square(int x) {
    return x * x;
}

int main() {
    printf("max(7, 12) = %d\\n", max(7, 12));
    printf("square(9) = %d\\n", square(9));
    return 0;
}`));
    list.push(new Example('⑦ 递归',
`#include <stdio.h>

int fact(int n) {
    if (n <= 1) return 1;
    return n * fact(n - 1);
}

int fib(int n) {
    if (n < 2) return n;
    return fib(n-1) + fib(n-2);
}

int main() {
    printf("10! = %d\\n", fact(10));
    printf("斐波那契前10项: ");
    for (int i = 0; i < 10; i++) {
        printf("%d ", fib(i));
    }
    printf("\\n");
    return 0;
}`));
    list.push(new Example('⑧ 数组',
`#include <stdio.h>

int main() {
    int scores[5] = {85, 92, 78, 96, 88};
    int sum = 0;
    int maxScore = 0;
    for (int i = 0; i < 5; i++) {
        sum += scores[i];
        if (scores[i] > maxScore) {
            maxScore = scores[i];
        }
    }
    printf("总分: %d\\n", sum);
    printf("平均分: %.1f\\n", sum / 5.0);
    printf("最高分: %d\\n", maxScore);

    scores[0] = 100;
    printf("修改后 scores[0] = %d\\n", scores[0]);
    return 0;
}`));
    list.push(new Example('⑨ 字符与字符串',
`#include <stdio.h>

int main() {
    char c = 'A';
    printf("字符: %c\\n", c);
    printf("字符串: %s\\n", "KaihongOS");
    printf("转义: 制表\\t制表\\n换行\\n");
    printf("十六进制: %x, 八进制: %o\\n", 255, 8);
    return 0;
}`));
    list.push(new Example('⑩ 位运算',
`#include <stdio.h>

int main() {
    int a = 12, b = 10;
    printf("%d & %d = %d\\n", a, b, a & b);
    printf("%d | %d = %d\\n", a, b, a | b);
    printf("%d ^ %d = %d\\n", a, b, a ^ b);
    printf("1 << 4 = %d\\n", 1 << 4);
    printf("16 >> 2 = %d\\n", 16 >> 2);
    return 0;
}`));
    list.push(new Example('⑪ scanf 输入',
`#include <stdio.h>

int main() {
    int a, b;
    printf("请输入两个整数: ");
    scanf("%d %d", &a, &b);
    printf("你输入的是 %d 和 %d\\n", a, b);
    printf("它们的和是 %d\\n", a + b);
    return 0;
}
// 提示: 点顶部「输入:关」切成「输入:开」，在标准输入里填 12 34 再运行`));
    list.push(new Example('⑫ getchar 逐字符',
`#include <stdio.h>

int main() {
    printf("请输入几个字符: ");
    int c = getchar();
    printf("第一个字符是 '%c'\\n", c);
    return 0;
}
// 提示: 标准输入填一个字符，如 A`));
    return list;
  }
}
