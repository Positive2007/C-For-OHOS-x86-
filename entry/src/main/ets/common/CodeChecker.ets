/**
 * KaihongCpp - 静态代码检查器
 * 对应传统 IDE 的“编译诊断”：不执行代码，先给出带行号/列号的错误与警告。
 * 纯字符串扫描，零 Kit 依赖。
 */

export class CheckIssue {
  line: number;
  column: number;
  level: number; // 0 = error, 1 = warning
  code: string;
  message: string;
  suggestion: string;

  constructor(line: number, column: number, level: number, code: string, message: string, suggestion: string) {
    this.line = line;
    this.column = column;
    this.level = level;
    this.code = code;
    this.message = message;
    this.suggestion = suggestion;
  }
}

export class CheckResult {
  issues: CheckIssue[];
  errorCount: number;
  warningCount: number;

  constructor(issues: CheckIssue[], errorCount: number, warningCount: number) {
    this.issues = issues;
    this.errorCount = errorCount;
    this.warningCount = warningCount;
  }
}

class StrippedLine {
  text: string;
  inBlock: boolean;

  constructor(text: string, inBlock: boolean) {
    this.text = text;
    this.inBlock = inBlock;
  }
}

class BracketItem {
  ch: string;
  line: number;
  column: number;

  constructor(ch: string, line: number, column: number) {
    this.ch = ch;
    this.line = line;
    this.column = column;
  }
}

export class CodeChecker {
  private static readonly TYPES: string[] = [
    'int', 'char', 'float', 'double', 'long', 'short', 'unsigned', 'signed',
    'const', 'void', 'static', 'bool'
  ];

  private static readonly KEYWORDS: string[] = [
    'if', 'else', 'for', 'while', 'do', 'break', 'continue', 'return', 'switch',
    'case', 'default', 'sizeof', 'struct', 'union', 'enum', 'typedef', 'extern',
    'register', 'volatile', 'inline', 'goto'
  ];

  private static readonly BUILTINS: string[] = [
    'printf', 'puts', 'putchar', 'scanf', 'getchar', 'abs', 'labs', 'pow',
    'sqrt', 'strlen', 'max', 'min', 'swap', 'main'
  ];

  private static contains(list: string[], word: string): boolean {
    for (let i = 0; i < list.length; i++) {
      if (list[i] === word) {
        return true;
      }
    }
    return false;
  }

  private static isLetter(c: string): boolean {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c === '_';
  }

  private static isDigit(c: string): boolean {
    return c >= '0' && c <= '9';
  }

  private static isWord(c: string): boolean {
    return CodeChecker.isLetter(c) || CodeChecker.isDigit(c);
  }

  /** 去掉注释与字符串/字符内容（用空格占位，保持列号一致），便于结构分析 */
  private static strip(line: string, wasInBlock: boolean): StrippedLine {
    const chars: string[] = [];
    let inBlock: boolean = wasInBlock;
    let i: number = 0;
    while (i < line.length) {
      const c: string = line.charAt(i);
      const n: string = i + 1 < line.length ? line.charAt(i + 1) : '';
      if (inBlock) {
        if (c === '*' && n === '/') {
          chars.push(' ', ' ');
          i += 2;
          inBlock = false;
        } else {
          chars.push(' ');
          i++;
        }
        continue;
      }
      if (c === '/' && n === '/') {
        while (i < line.length) {
          chars.push(' ');
          i++;
        }
        break;
      }
      if (c === '/' && n === '*') {
        chars.push(' ', ' ');
        i += 2;
        inBlock = true;
        continue;
      }
      if (c === '"' || c === "'") {
        const quote: string = c;
        chars.push(' ');
        i++;
        while (i < line.length) {
          const q: string = line.charAt(i);
          chars.push(' ');
          i++;
          if (q === '\\' && i < line.length) {
            chars.push(' ');
            i++;
            continue;
          }
          if (q === quote) {
            break;
          }
        }
        continue;
      }
      chars.push(c);
      i++;
    }
    return new StrippedLine(chars.join(''), inBlock);
  }

  private static add(out: CheckIssue[], line: number, column: number, level: number,
    code: string, message: string, suggestion: string): void {
    let duplicate: boolean = false;
    for (let i = 0; i < out.length; i++) {
      if (out[i].line === line && out[i].code === code && out[i].column === column) {
        duplicate = true;
      }
    }
    if (!duplicate) {
      out.push(new CheckIssue(line, column, level, code, message, suggestion));
    }
  }

  static check(code: string): CheckResult {
    const issues: CheckIssue[] = [];
    const lines: string[] = code.split('\n');
    const stripped: StrippedLine[] = [];
    let inBlock: boolean = false;

    for (let i = 0; i < lines.length; i++) {
      const s: StrippedLine = CodeChecker.strip(lines[i], inBlock);
      stripped.push(s);
      inBlock = s.inBlock;
    }

    // 1) 中文标点
    const chineseMarks: string = '；，（）｛｝［］：？！“”‘’、';
    const asciiMarks: string[] = [';', ',', '(', ')', '{', '}', '[', ']', ':', '?', '!', '"', '"', "'", "'", ','];
    for (let i = 0; i < lines.length; i++) {
      for (let j = 0; j < lines[i].length; j++) {
        const idx: number = chineseMarks.indexOf(lines[i].charAt(j));
        if (idx >= 0) {
          CodeChecker.add(issues, i + 1, j + 1, 0, 'C1001',
            '使用了中文标点「' + lines[i].charAt(j) + '」',
            'C 语言只认半角符号，请改为「' + asciiMarks[idx] + '」');
        }
      }
    }

    // 2) 括号配对 + 3) 引号闭合
    const stack: BracketItem[] = [];
    const pair: string = ')]}';
    for (let i = 0; i < lines.length; i++) {
      const text: string = stripped[i].text;
      for (let j = 0; j < text.length; j++) {
        const c: string = text.charAt(j);
        if (c === '(' || c === '[' || c === '{') {
          stack.push(new BracketItem(c, i + 1, j + 1));
        } else if (c === ')' || c === ']' || c === '}') {
          if (stack.length === 0) {
            CodeChecker.add(issues, i + 1, j + 1, 0, 'C1002',
              '多余的右括号「' + c + '」', '删除它，或补上对应的左括号');
          } else {
            const top: BracketItem = stack[stack.length - 1];
            const expect: string = top.ch === '(' ? ')' : (top.ch === '[' ? ']' : '}');
            if (c !== expect) {
              CodeChecker.add(issues, i + 1, j + 1, 0, 'C1003',
                '括号不匹配：期望「' + expect + '」，实际是「' + c + '」',
                '第 ' + top.line + ' 行的「' + top.ch + '」没有正确闭合');
              stack.pop();
            } else {
              stack.pop();
            }
          }
        }
      }
      // 原始行里的引号闭合检查（忽略转义）
      for (let q = 0; q < 2; q++) {
        const quote: string = q === 0 ? '"' : "'";
        let count: number = 0;
        let k: number = 0;
        while (k < lines[i].length) {
          const ch: string = lines[i].charAt(k);
          if (ch === '\\') {
            k += 2;
            continue;
          }
          if (ch === quote) {
            count++;
          }
          k++;
        }
        if (count % 2 === 1) {
          CodeChecker.add(issues, i + 1, 1, 0, q === 0 ? 'C1004' : 'C1005',
            q === 0 ? '字符串缺少结束引号' : '字符常量缺少结束引号',
            '补一个 ' + quote + '，注意转义字符用 \\' + quote);
        }
      }
    }
    for (let i = 0; i < stack.length; i++) {
      const b: BracketItem = stack[i];
      CodeChecker.add(issues, b.line, b.column, 0, 'C1006',
        '括号「' + b.ch + '」未闭合', '在合适位置补上右括号');
    }
    if (inBlock) {
      CodeChecker.add(issues, lines.length, 1, 0, 'C1007',
        '多行注释 /* 没有闭合', '在文件末尾补上 */');
    }

    // 收集声明
    const declared: string[] = [];
    const functions: string[] = [];
    for (let i = 0; i < lines.length; i++) {
      const text: string = stripped[i].text;
      let j: number = 0;
      while (j < text.length) {
        if (CodeChecker.isLetter(text.charAt(j))) {
          const start: number = j;
          while (j < text.length && CodeChecker.isWord(text.charAt(j))) {
            j++;
          }
          const word: string = text.substring(start, j);
          let k: number = j;
          while (k < text.length && (text.charAt(k) === ' ' || text.charAt(k) === '\t')) {
            k++;
          }
          const isType: boolean = CodeChecker.contains(CodeChecker.TYPES, word);
          if (isType) {
            // 类型后的标识符算已声明（含逗号分隔的多个变量）
            let p: number = j;
            while (p < text.length) {
              while (p < text.length && (text.charAt(p) === ' ' || text.charAt(p) === '\t' || text.charAt(p) === ',' ||
                text.charAt(p) === '*' || text.charAt(p) === '&')) {
                p++;
              }
              const s2: number = p;
              while (p < text.length && CodeChecker.isWord(text.charAt(p))) {
                p++;
              }
              if (p > s2) {
                const varName: string = text.substring(s2, p);
                if (!CodeChecker.contains(declared, varName)) {
                  declared.push(varName);
                }
              } else {
                break;
              }
              while (p < text.length && text.charAt(p) !== ',' && text.charAt(p) !== ';' && text.charAt(p) !== ')') {
                p++;
              }
              if (p >= text.length || text.charAt(p) !== ',') {
                break;
              }
              p++;
            }
          } else if (CodeChecker.isLetter(word) && k < text.length && text.charAt(k) === '(') {
            // 函数调用或函数定义
            if (!CodeChecker.contains(CodeChecker.BUILTINS, word) &&
              !CodeChecker.contains(CodeChecker.KEYWORDS, word) &&
              !CodeChecker.contains(functions, word)) {
              functions.push(word);
            }
          }
          continue;
        }
        j++;
      }
    }

    // 4) if/while/for 条件中的赋值号
    for (let i = 0; i < lines.length; i++) {
      const text: string = stripped[i].text;
      const trimmed: string = text.trim();
      if (trimmed.indexOf('if') === 0 || trimmed.indexOf('while') === 0 || trimmed.indexOf('for') === 0) {
        const open: number = text.indexOf('(');
        const close: number = text.lastIndexOf(')');
        if (open >= 0 && close > open) {
          // for 循环第一段是初始化表达式，允许写 i = 0，只检查第一个分号之后
          let from: number = open + 1;
          if (trimmed.indexOf('for') === 0) {
            const semi: number = text.indexOf(';', open);
            if (semi > open && semi < close) {
              from = semi + 1;
            }
          }
          for (let j = from; j < close; j++) {
            if (text.charAt(j) === '=') {
              const prev: string = j > 0 ? text.charAt(j - 1) : '';
              const next: string = j + 1 < text.length ? text.charAt(j + 1) : '';
              if (prev !== '=' && prev !== '!' && prev !== '<' && prev !== '>' && prev !== '+' &&
                prev !== '-' && prev !== '*' && prev !== '/' && prev !== '%' && next !== '=') {
                CodeChecker.add(issues, i + 1, j + 1, 1, 'C2001',
                  '条件里使用了赋值号 =', '比较相等应该用 ==，除非你确实想先赋值再判断');
              }
            }
          }
        }
      }
    }

    // 5) 可能缺少分号
    const stmtStarts: string[] = ['return', 'break', 'continue', 'printf', 'puts', 'putchar'];
    for (let i = 0; i < lines.length; i++) {
      const text: string = stripped[i].text;
      const trimmed: string = text.trim();
      if (trimmed.length === 0 || trimmed.charAt(0) === '#') {
        continue;
      }
      const last: string = trimmed.charAt(trimmed.length - 1);
      if (last === ';' || last === '{' || last === '}' || last === ',' || last === ':') {
        continue;
      }
      const firstWordEnd: number = CodeChecker.firstWordEnd(trimmed);
      const firstWord: string = trimmed.substring(0, firstWordEnd);
      if (CodeChecker.contains(CodeChecker.KEYWORDS, firstWord) && firstWord !== 'return' &&
        firstWord !== 'break' && firstWord !== 'continue') {
        continue;
      }
      if (!CodeChecker.isLetter(last) && !CodeChecker.isDigit(last) && last !== ')' && last !== ']') {
        continue;
      }
      // 函数定义：下一行是 { 的开括号形式
      if (last === ')' && CodeChecker.contains(functions, trimmed.substring(0, firstWordEnd))) {
        continue;
      }
      if (CodeChecker.contains(stmtStarts, firstWord) ||
        CodeChecker.contains(CodeChecker.TYPES, firstWord) ||
        CodeChecker.isLetter(last) || last === ')') {
        CodeChecker.add(issues, i + 1, text.lastIndexOf(last) + 1, 1, 'C2002',
          '这一行可能缺少分号 ;', '语句末尾要写分号，函数定义和预处理指令除外');
      }
    }

    // 6) 未声明标识符 / 7) 未定义函数
    for (let i = 0; i < lines.length; i++) {
      const text: string = stripped[i].text;
      const head: string = text.trim();
      if (head.length > 0 && head.charAt(0) === '#') {
        continue; // 预处理整行跳过
      }
      let j: number = 0;
      while (j < text.length) {
        if (CodeChecker.isLetter(text.charAt(j))) {
          const start: number = j;
          while (j < text.length && CodeChecker.isWord(text.charAt(j))) {
            j++;
          }
          const word: string = text.substring(start, j);
          let k: number = j;
          while (k < text.length && (text.charAt(k) === ' ' || text.charAt(k) === '\t')) {
            k++;
          }
          if (CodeChecker.contains(CodeChecker.KEYWORDS, word) ||
            CodeChecker.contains(CodeChecker.TYPES, word) ||
            CodeChecker.contains(CodeChecker.BUILTINS, word)) {
            continue;
          }
          if (k < text.length && text.charAt(k) === '(') {
            if (!CodeChecker.contains(functions, word)) {
              CodeChecker.add(issues, i + 1, start + 1, 0, 'C3001',
                '未定义的函数 ' + word + '()', '检查拼写，或补上函数定义');
            }
          } else if (text.charAt(start - 1) !== '.' && text.charAt(start - 1) !== '#') {
            if (!CodeChecker.contains(declared, word) && !CodeChecker.contains(functions, word)) {
              CodeChecker.add(issues, i + 1, start + 1, 1, 'C3002',
                '未声明的标识符 ' + word, '使用前先声明，例如 int ' + word + ' = 0;');
            }
          }
          continue;
        }
        j++;
      }
    }

    // 8) main 函数
    let hasMain: boolean = false;
    for (let i = 0; i < lines.length; i++) {
      if (stripped[i].text.indexOf('main') >= 0) {
        hasMain = true;
        break;
      }
    }
    if (code.trim().length > 0 && !hasMain) {
      CodeChecker.add(issues, 1, 1, 1, 'C4001',
        '没有找到 main 函数', '程序需要从 int main() 开始执行');
    }

    // 9) printf 格式符与参数数量粗查
    for (let i = 0; i < lines.length; i++) {
      const text: string = lines[i];
      const p: number = text.indexOf('printf');
      if (p < 0) {
        continue;
      }
      const q1: number = text.indexOf('"', p);
      if (q1 < 0) {
        continue;
      }
      const q2: number = text.indexOf('"', q1 + 1);
      if (q2 < 0) {
        continue;
      }
      const fmt: string = text.substring(q1 + 1, q2);
      let specs: number = 0;
      let m: number = 0;
      while (m < fmt.length) {
        if (fmt.charAt(m) === '%' && m + 1 < fmt.length) {
          if (fmt.charAt(m + 1) === '%') {
            m += 2;
            continue;
          }
          specs++;
          m += 2;
          continue;
        }
        m++;
      }
      const tail: string = text.substring(q2 + 1);
      let commas: number = 0;
      let depth: number = 0;
      for (let m = 0; m < tail.length; m++) {
        const ch: string = tail.charAt(m);
        if (ch === '(' || ch === '[') {
          depth++;
        } else if (ch === ')' || ch === ']') {
          depth--;
          if (depth < 0) {
            depth = 0;
          }
        } else if (ch === ',' && depth === 0) {
          commas++;
        }
      }
      if (specs > 0 && commas !== specs - 1 && commas !== specs) {
        CodeChecker.add(issues, i + 1, p + 1, 1, 'C4002',
          'printf 格式符与参数数量可能不匹配', '格式符有 ' + specs + ' 个，逗号分隔的参数有 ' + commas + ' 个');
      }
    }

    let errorCount: number = 0;
    let warningCount: number = 0;
    for (let i = 0; i < issues.length; i++) {
      if (issues[i].level === 0) {
        errorCount++;
      } else {
        warningCount++;
      }
    }
    return new CheckResult(issues, errorCount, warningCount);
  }

  private static firstWordEnd(text: string): number {
    let i: number = 0;
    while (i < text.length && CodeChecker.isWord(text.charAt(i))) {
      i++;
    }
    return i;
  }

  /** 把诊断结果格式化成输出面板文本 */
  static format(result: CheckResult): string {
    if (result.issues.length === 0) {
      return '检查通过：没有发现问题。\n代码可以先点「运行」执行。';
    }
    let s: string = '静态检查：' + result.errorCount + ' 个错误，' + result.warningCount + ' 个警告\n';
    s += '----------------------------------------\n';
    for (let i = 0; i < result.issues.length; i++) {
      const it: CheckIssue = result.issues[i];
      s += (it.level === 0 ? '[错误] ' : '[警告] ') + '第' + it.line + '行 第' + it.column + '列  ' +
        it.code + '\n  ' + it.message + '\n  建议: ' + it.suggestion + '\n';
    }
    return s;
  }
}
