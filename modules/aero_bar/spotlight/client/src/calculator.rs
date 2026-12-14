// Keep the operator order used by the original Spotlight calculator.
fn precedence(operator: u8) -> u8 {
    match operator {
        b'+' => 1,
        b'-' => 2,
        b'/' => 3,
        b'*' => 4,
        b'^' => 5,
        _ => 0,
    }
}

fn apply(operator: u8, values: &mut Vec<f64>) -> Option<()> {
    let right = values.pop()?;
    let left = values.pop()?;
    let result = match operator {
        b'+' => left + right,
        b'-' => left - right,
        b'*' => left * right,
        b'/' => left / right,
        b'^' => left.powf(right),
        _ => return None,
    };
    values.push(result);
    Some(())
}

fn evaluate(query: &str) -> Option<f64> {
    let mut values = Vec::new();
    let mut operators = Vec::new();
    let mut expect_value = true;
    let mut input = query.as_bytes().iter().copied().enumerate().peekable();

    while let Some((start, byte)) = input.next() {
        match byte {
            b' ' => continue,
            b'(' if expect_value => operators.push(byte),
            b'0'..=b'9' | b'.' if expect_value => {
                let mut end = start + 1;
                while input
                    .next_if(|(_, b)| b.is_ascii_digit() || *b == b'.')
                    .is_some()
                {
                    end += 1;
                }
                values.push(query[start..end].parse().ok()?);
                expect_value = false;
            }
            b')' if !expect_value => {
                while let Some(operator) = operators.pop() {
                    if operator == b'(' {
                        break;
                    }
                    apply(operator, &mut values)?;
                }
            }
            operator if !expect_value && precedence(operator) > 0 => {
                while let Some(&top) = operators.last() {
                    if precedence(top) < precedence(operator) {
                        break;
                    }
                    operators.pop();
                    apply(top, &mut values)?;
                }
                operators.push(operator);
                expect_value = true;
            }
            _ => return None,
        }
    }

    if expect_value {
        return None;
    }
    // Show the current result even while the user is typing a group.
    while let Some(operator) = operators.pop() {
        if operator != b'(' {
            apply(operator, &mut values)?;
        }
    }
    values.pop()
}

pub fn answer(query: &str) -> String {
    if let Some(value) = evaluate(query) {
        format!("{:.45}", value.to_string())
    } else if query.bytes().any(|byte| precedence(byte) > 0) {
        "Err".into()
    } else {
        String::new()
    }
}

#[cfg(test)]
mod tests {
    use super::answer;

    #[test]
    fn calculator_results() {
        for (query, expected) in [
            ("1 * 2 - 1 + 3 / 2", "2.5"),
            ("2 * (3 + 4)", "14"),
            ("2^3^2", "64"),
            ("12/2*3", "2"),
            ("(1+2", "3"),
            ("2+", "Err"),
            ("2..1+1", "Err"),
            ("firefox", ""),
        ] {
            assert_eq!(answer(query), expected, "{query}");
        }
    }

    #[test]
    fn long_expressions() {
        let groups = 50_000;
        assert_eq!(
            answer(&format!("{}1{}", "(1+".repeat(groups), ")".repeat(groups))),
            "50001"
        );
        assert_eq!(answer(&format!("{}1", "1+".repeat(groups))), "50001");
    }
}
